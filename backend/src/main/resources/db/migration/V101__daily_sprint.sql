create table daily_sprint (
    player_id uuid not null references player_account(id) on delete cascade,
    play_day date not null,
    progress integer not null,
    streak integer not null,
    completed_at timestamp with time zone,
    primary key(player_id, play_day)
);
