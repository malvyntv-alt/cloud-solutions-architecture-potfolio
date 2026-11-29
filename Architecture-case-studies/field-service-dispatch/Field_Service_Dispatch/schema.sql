CREATE TABLE IF NOT EXISTS work_orders (
    id integer PRIMARY KEY,
    region text NOT NULL,
    customer text NOT NULL,
    job_type text NOT NULL,
    technician text,
    status text NOT NULL DEFAULT 'open'
        CHECK (status IN ('open', 'assigned', 'in_progress', 'completed')),
    version integer NOT NULL DEFAULT 0,
    created_at timestamptz NOT NULL DEFAULT now(),
    started_at timestamptz,
    completed_at timestamptz
);

CREATE TABLE IF NOT EXISTS work_order_events (
    work_order_id integer REFERENCES work_orders(id),
    version integer,
    actor text NOT NULL,
    old_status text NOT NULL,
    new_status text NOT NULL,
    old_technician text,
    new_technician text NOT NULL,
    occurred_at timestamptz NOT NULL DEFAULT now(),
    PRIMARY KEY (work_order_id, version)
);

INSERT INTO work_orders (id, region, customer, job_type)
VALUES (1, 'DFW', 'Northstar', 'repair'), (2, 'DFW', 'Summit', 'install'),
       (3, 'Austin', 'Summit', 'repair')
ON CONFLICT DO NOTHING;
