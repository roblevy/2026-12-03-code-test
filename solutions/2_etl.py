import pathlib
from datetime import datetime
from decimal import Decimal
from pprint import pprint
from typing import TypedDict

import pandas as pd
import pandera.pandas as pa
from sqlalchemy import create_engine

HERE = pathlib.Path(__file__).parent
QUERY_PATH = HERE / "1_trades.sql"
DBHOST = "localhost"
DBUSER = "postgres"
DBPORT = 15432
sync_engine = create_engine(f"postgresql+psycopg://{DBUSER}:@{DBHOST}:{DBPORT}")


class TradeSchema(pa.DataFrameModel):
    trade_id: int
    trader_id: str
    instrument: str
    notional: int
    price: Decimal
    trade_ts: datetime
    is_suspected_dupe: bool
    running_notional: int
    notional_rank: int

    class Config:
        strict = False
        coerce = True
        drop_invalid_rows = True


class PipelineStats(TypedDict):
    rows_in: int
    rows_rejected: int
    rows_out: int


class PipelineResult(TypedDict):
    clean: pd.DataFrame
    rejected: pd.DataFrame
    stats: PipelineStats


def get_dataframe():
    with sync_engine.connect() as connection:
        return pd.read_sql(QUERY_PATH.read_text(), connection)


def run_pipeline(source_df: pd.DataFrame) -> PipelineResult:
    valid, invalid = validate(source_df)
    valid, duplicates = deduplicate(valid)
    return {
        "clean": valid,
        "rejected": pd.concat((invalid, duplicates), axis=0).drop_duplicates(),  # type: ignore
        "stats": {
            "rows_in": source_df.shape[0],
            "rows_rejected": source_df.shape[0] - valid.shape[0],
            "rows_out": valid.shape[0],
        },
    }


def validate(source_df: pd.DataFrame) -> tuple[pd.DataFrame, pd.DataFrame]:
    """Validate against TradeSchema. Returns a (valid, not valid) tuple."""
    valid_df = TradeSchema.validate(source_df, lazy=True)
    row_is_valid = source_df.index.isin(valid_df.index)
    return source_df[row_is_valid], source_df[~row_is_valid]  # type: ignore


def deduplicate(source_df: pd.DataFrame):
    deduplicated = source_df.drop_duplicates(
        ("trader_id", "instrument", "trade_ts"), keep="last"
    )
    kept = source_df.index.isin(deduplicated.index)
    return deduplicated, source_df[~kept]


if __name__ == "__main__":
    pprint(run_pipeline(get_dataframe()))
