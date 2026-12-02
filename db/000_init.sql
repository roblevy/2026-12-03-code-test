DROP TABLE IF EXISTS trades;

CREATE TABLE trades (
    trade_id int PRIMARY KEY,
    trader_id text,
    instrument text,
    notional int,
    price float,
    trade_ts timestamptz
);

INSERT INTO trades
VALUES
    (3001, 'T01', 'POWER_DE_2026', 150000, 85.2, '2025-09-01 08:00:12'),
    (3002, 'T01', 'POWER_DE_2026', 150000, 85.2, '2025-09-01 08:00:45'),
    (3003, 'T02', 'GAS_TTF_Q1_26', 320000, 42.75, '2025-09-01 09:15:00'),
    (3004, 'T01', 'POWER_DE_2026', 150000, 86.1, '2025-09-01 10:30:00'),
    (3005, 'T02', 'GAS_TTF_Q1_26', 320000, 42.75, '2025-09-01 09:15:28'),
    (3006, 'T03', 'BRENT_DEC_25', 500000, 71.5, '2025-09-01 11:00:00'),
    (3007, 'T03', 'BRENT_DEC_25', 250000, 71.8, '2025-09-01 11:05:00');

