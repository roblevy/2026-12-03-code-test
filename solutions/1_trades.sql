WITH suspected_dupes AS (
    SELECT
        t1.trade_id
    FROM
        trades t1,
        trades t2
    WHERE
        -- This avoids matching trades with themselves
        t1.trade_id <> t2.trade_id
        AND t1.instrument = t2.instrument
        AND t1.notional = t2.notional
        AND t1.price = t2.price
        AND t1.trade_ts - t2.trade_ts < interval '60 seconds'
)
SELECT
    trades.trade_id,
    trades.trader_id,
    trades.instrument,
    trades.notional,
    trades.price,
    trades.trade_ts,
    suspected_dupes.trade_id IS NOT NULL AS is_suspected_dupe,
    sum(trades.notional) OVER (PARTITION BY trades.trader_id ORDER BY trade_ts) AS running_notional,
    -- rank() allows ties. To break the tie (possibly arbitrarily?) we could use
    -- row_number here
    rank() OVER (PARTITION BY trades.instrument ORDER BY notional DESC) AS notional_rank
FROM
    trades
    LEFT JOIN suspected_dupes ON trades.trade_id = suspected_dupes.trade_id
    -- For a very large table, it might be worth considering the following:
    --
    -- Only search for duplicate trades among trades created in the last day, for
    -- example. Previous duplicates should already have been flagged on previous days!
    --
    -- Partition the table by the instrument. This is probably a finite set of values
    -- and would therefore require little maintenance, just when a new instrument is
    -- traded.
    --
    -- Calculate the running_notional and notional_rank at insert time, backfilling
    -- existing trades with a query very similar to this.
