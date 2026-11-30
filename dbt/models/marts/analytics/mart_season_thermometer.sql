{#
  Termômetro da temporada: como a nota e o público dos animes em exibição evoluem semana a semana.

  Escopo: os animes da temporada corrente (a do dia da extração mais recente) e os que ainda estão
  no ar — continuações longas, por exemplo, que estrearam em temporadas anteriores.
  Grão: anime × dia de extração. A série vem de fct_anime_metrics_snapshot, que a coleta semanal
  (`malpipe weekly`) alimenta.

  - score_change: variação desde a extração anterior.
  - score_change_total: variação desde a primeira extração com nota — o quanto a nota "assentou".
#}
with snapshots as (
    select * from {{ ref('fct_anime_metrics_snapshot') }}
),

current_season as (
    select
        year(max(snapshot_date)) as season_year,
        case
            when month(max(snapshot_date)) <= 3 then 'winter'
            when month(max(snapshot_date)) <= 6 then 'spring'
            when month(max(snapshot_date)) <= 9 then 'summer'
            else 'fall'
        end                      as season_name
    from snapshots
),

scope as (
    select
        a.mal_id,
        a.title,
        a.season_key,
        a.media_type,
        a.airing_status,
        a.main_studio_name,
        a.season_year = c.season_year and a.season_name = c.season_name as is_current_season
    from {{ ref('dim_anime') }} a
    cross join current_season c
    where a.airing_status = 'currently_airing'
       or (a.season_year = c.season_year and a.season_name = c.season_name)
),

series as (
    select
        s.mal_id,
        s.snapshot_date,
        s.mean_score,
        s.num_scoring_users,
        s.num_list_users,
        s.score_rank,
        s.popularity_rank,
        row_number() over w                                          as snapshot_number,
        count(*) over (partition by s.mal_id)                         as num_snapshots,
        lag(s.snapshot_date) over w                                   as prev_snapshot_date,
        lag(s.mean_score) over w                                      as prev_mean_score,
        lag(s.num_list_users) over w                                  as prev_members,
        first_value(s.mean_score ignore nulls) over w_all             as first_mean_score,
        first_value(s.num_list_users) over w_all                      as first_members
    from snapshots s
    where s.mal_id in (select mal_id from scope)
    window
        w as (partition by s.mal_id order by s.snapshot_date),
        w_all as (partition by s.mal_id order by s.snapshot_date
                  rows between unbounded preceding and unbounded following)
)

select
    s.mal_id,
    sc.title,
    sc.season_key,
    sc.media_type,
    sc.airing_status,
    sc.main_studio_name,
    sc.is_current_season,
    s.snapshot_date,
    s.snapshot_number,
    s.num_snapshots,
    s.snapshot_number = s.num_snapshots                                       as is_latest,
    s.prev_snapshot_date,
    date_diff('day', s.prev_snapshot_date, s.snapshot_date)                   as days_since_prev,
    s.mean_score,
    round(s.mean_score - s.prev_mean_score, 3)                                as score_change,
    round(s.mean_score - s.first_mean_score, 3)                               as score_change_total,
    s.num_scoring_users,
    s.num_list_users                                                          as members,
    s.num_list_users - s.prev_members                                         as members_gained,
    s.num_list_users - s.first_members                                        as members_gained_total,
    s.score_rank,
    s.popularity_rank
from series s
join scope sc using (mal_id)
