# Senior Data Engineer Technical Assessment

A Dockerised postgres instance, prepopulated with the data from the `db/`
folder, a SQL query and a simple Python script for a bit of Pandas munging.

## Start the containerised database

```bash
# Add -d if you want the database running in the background
docker compose exec db up
```


## Install the Python dependencies

Activate your virtual environment, then:

```shell
pip install -r requirements.txt
```

## Run queries

For example:

```bash
./run_query solutions/1_trades.sql
```


## Run the pipeline

```bash
python solutions/2_etl.py
```


## Written answers to Q3

### Idempotency

Idempotent inserts are best handled by the database itself. I would define a
sensible idempotency key (in this case, probably just `trade_id`) then specify
in my insert query:

```sql
INSERT INTO ... 
... ON CONFLICT DO NOTHING
```


Or, if we're lucky enough to be using a recent version of Postgres, there's
also:

```sql
... ON CONFLICT DO SELECT RETURNING *
```

which will return all the rows in the database which caused a conflict with our
importing rows.

### Retry and error handling

In the case of temporary problems connecting to the database, I would be
tempted to retry at the task level, rather than being clever at the application
level with retries. In other words, letting the application fail ungracefully
and letting the task handler deal with it.

If your tasks are idempotent and clearly time-bound (i.e. load data for this
specific absolute time window), then it's safe to have the task queue do the
retrying in the event that anything goes wrong. This should include exponential
back-off for the task (try again in 1 minute, then 3 minutes, then 10 minutes
etc.) and, for example, a Slack alert which tells a channel that a job failed.

Application-level errors are different of course: if there's something which
developers can predict might go wrong, and which can realistically be handled
elegantly without simply trying again, then that should be handled in the
Python code. A possible example might be an implausible value in a number
column (a "fat finger" error). In these cases, we can maybe replace the
implausible value with a placeholder of some kind (-1?) and send the
implausible value somewhere else to be dealt with "later". This would need
alerting too of course, otherwise "later" will never arrive!

### Orchestration tooling

I would use a self-hosted Airflow instance with an external task-database so
that any particular instance of Airflow can crash safely without losing job
history. Long-running tasks would be scheduled to run in, for example,
Kubernetes pods, with the Kubernetes instance itself connected to DataDog for
log aggregation and Grafana for monitoring. Sentry would provide alerting for
when a Kubernetes job fails with, for example, out-of-memory.

### Schema evolution

There are two types of schema evolution:

- Those under which old data is still valid (e.g. a nullable column)
- Those where old data is now invalid (a non-nullable column without an obvious
default, a completely new data model.)

The first type is easy of course. Any backfilling of old values can be done at
leisure after the migration.

The second type requires careful planning. In the very worst case scenario,
where inserts are constant and rapid, and old values must be present in order
to calculate running totals etc. you may have to consider support both schemas
simultaneously while the migration happens. This might mean application code
which reads from the old schema _and_ the new schema and combines the results
in memory as required. Or it might mean writing to both the old schema and the
new schema, then dealing with the duplicates after the migration is complete.

A more common scenario is that a little bit of downtime is acceptable and writes
will either be rejected, in which case a "down for maintenance" screen might be
pushed to the client for a while, or will back up within a system such as
Kafka, awaiting eventual landing into the database.

In these cases, depending on the size of the tables being migrated, it may make
sense to have a cut-off date for the "go-live" of the migration. Records before
the cut-off will be migrated to the new tables ahead of time at leisure. Then,
when we're ready to make the switch, the code deploys, and the remaining
records are migrated during an unavailability window where it is expected that
any new writes will be lost. Because historical records have already been
migrated, this window can be relatively short.

In the event that something goes wrong, we can simply redraw the cut-off for a
later date and try again.
