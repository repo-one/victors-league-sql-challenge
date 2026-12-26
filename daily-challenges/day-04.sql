-- @day: 04
-- @title: Players and staff
-- @format: 1

-- =====================================================================
-- Victors League - The Business of Football
-- Day 04: Players and staff
--
-- Lesson: daily-challenges/day-04.md
-- Connect to the victors_league database first. Every query here only
-- reads, so nothing needs a reset. Place the cursor in one query and
-- choose SQL Editor > Execute SQL query.
-- =====================================================================


-- =====================================================================
-- @exercise D04-Q01: Show one squad on a fixed date
-- @kind: read
-- @order: player_name, player_id
-- =====================================================================

-- @standard
select
    player_id,
    player_name,
    position_name,
    start_date,
    end_date
from vl.v_player_contract
where club_name = 'Gunners FC'
  and (
      select as_of_date
      from vl.named_date
      where date_code = 'OPENING_NIGHT'
  ) between start_date and end_date
order by player_name, player_id;
-- @end

-- @overkill
-- Step 1: which day does each date code stand for?
select
    calendar.date_code,
    calendar.as_of_date,
    calendar.description
from vl.named_date as calendar
order by calendar.as_of_date;

-- Step 2: how many contracts does the club have if I ignore the date?
select
    count(*) as contracts,
    count(distinct contract.player_id) as different_players
from vl.v_player_contract as contract
where contract.club_name = 'Gunners FC';

-- Step 3: which contracts ended the day before, or started on the day?
select
    contract.player_id,
    contract.player_name,
    contract.start_date,
    contract.end_date
from vl.v_player_contract as contract
where contract.club_name = 'Gunners FC'
  and (
      contract.end_date = (
          select calendar.as_of_date
          from vl.named_date as calendar
          where calendar.date_code = 'PRE_TRANSFER'
      )
      or contract.start_date = (
          select calendar.as_of_date
          from vl.named_date as calendar
          where calendar.date_code = 'OPENING_NIGHT'
      )
  )
order by contract.start_date, contract.player_id;

-- Answer: the same squad, with the two ends of the contract tested separately
select
    contract.player_id,
    contract.player_name,
    contract.position_name,
    contract.start_date,
    contract.end_date
from vl.v_player_contract as contract
where contract.club_name = 'Gunners FC'
  and contract.start_date <= (
      select calendar.as_of_date
      from vl.named_date as calendar
      where calendar.date_code = 'OPENING_NIGHT'
  )
  and contract.end_date >= (
      select calendar.as_of_date
      from vl.named_date as calendar
      where calendar.date_code = 'OPENING_NIGHT'
  )
order by contract.player_name, contract.player_id;
-- @end


-- =====================================================================
-- @exercise D04-Q02: List the goalkeepers
-- @kind: read
-- @order: club_name, player_name, player_id
-- =====================================================================

-- @standard
select
    club_name,
    player_id,
    player_name,
    position_code,
    position_name
from vl.v_player_contract
where position_code = 'GK'
  and (
      select as_of_date
      from vl.named_date
      where date_code = 'SETTLEMENT'
  ) between start_date and end_date
order by club_name, player_name, player_id;
-- @end

-- @overkill
-- Step 1: which codes belong to the goalkeeper line?
select
    lookup.position_code,
    lookup.position_name,
    lookup.position_line
from vl.player_position as lookup
where lookup.position_line = 'Goalkeeper';

-- Step 2: how many current players does each position have?
select
    contract.position_code,
    contract.position_name,
    count(*) as current_players
from vl.v_player_contract as contract
where (
    select calendar.as_of_date
    from vl.named_date as calendar
    where calendar.date_code = 'SETTLEMENT'
) between contract.start_date and contract.end_date
group by
    contract.position_code,
    contract.position_name
order by contract.position_code;

-- Answer: the same goalkeepers, with the code taken from the lookup table
select
    contract.club_name,
    contract.player_id,
    contract.player_name,
    contract.position_code,
    contract.position_name
from vl.v_player_contract as contract
where contract.position_code in (
    select lookup.position_code
    from vl.player_position as lookup
    where lookup.position_line = 'Goalkeeper'
)
  and (
      select calendar.as_of_date
      from vl.named_date as calendar
      where calendar.date_code = 'SETTLEMENT'
  ) between contract.start_date and contract.end_date
order by contract.club_name, contract.player_name, contract.player_id;
-- @end


-- =====================================================================
-- @exercise D04-Q03: Find players above a salary limit
-- @kind: read
-- @order: annual_base_salary desc, player_id
-- =====================================================================

-- @standard
select
    player_id,
    player_name,
    club_name,
    annual_base_salary
from vl.v_player_contract
where annual_base_salary > 5000000
  and (
      select as_of_date
      from vl.named_date
      where date_code = 'SETTLEMENT'
  ) between start_date and end_date
order by annual_base_salary desc, player_id;
-- @end

-- @overkill
-- Step 1: where does every current player fall: above, not above or unknown?
select
    count(*) as current_players,
    count(*) filter (where contract.annual_base_salary > 5000000) as above_limit,
    count(*) filter (where contract.annual_base_salary <= 5000000) as at_or_below_limit,
    count(*) filter (where contract.annual_base_salary is null) as not_disclosed
from vl.v_player_contract as contract
where (
    select calendar.as_of_date
    from vl.named_date as calendar
    where calendar.date_code = 'SETTLEMENT'
) between contract.start_date and contract.end_date;

-- Step 2: who is exactly on the limit, and who has no salary recorded?
select
    contract.player_id,
    contract.player_name,
    contract.club_name,
    contract.contract_type,
    contract.annual_base_salary
from vl.v_player_contract as contract
where (
    contract.annual_base_salary = 5000000
    or contract.annual_base_salary is null
)
  and (
      select calendar.as_of_date
      from vl.named_date as calendar
      where calendar.date_code = 'SETTLEMENT'
  ) between contract.start_date and contract.end_date
order by contract.player_id;

-- Answer: the same players, with every column qualified
select
    contract.player_id,
    contract.player_name,
    contract.club_name,
    contract.annual_base_salary
from vl.v_player_contract as contract
where contract.annual_base_salary > 5000000
  and (
      select calendar.as_of_date
      from vl.named_date as calendar
      where calendar.date_code = 'SETTLEMENT'
  ) between contract.start_date and contract.end_date
order by contract.annual_base_salary desc, contract.player_id;
-- @end


-- =====================================================================
-- @exercise D04-Q04: List the positions in use
-- @kind: read
-- @order: position_code
-- =====================================================================

-- @standard
select distinct
    position_code,
    position_name
from vl.v_player_contract
where (
    select as_of_date
    from vl.named_date
    where date_code = 'SETTLEMENT'
) between start_date and end_date
order by position_code;
-- @end

-- @overkill
-- Step 1: how many positions are allowed?
select count(*) as allowed_positions
from vl.player_position;

-- Step 2: which allowed positions have no current player?
select
    lookup.position_code,
    lookup.position_name
from vl.player_position as lookup
where lookup.position_code not in (
    select contract.position_code
    from vl.v_player_contract as contract
    where (
        select calendar.as_of_date
        from vl.named_date as calendar
        where calendar.date_code = 'SETTLEMENT'
    ) between contract.start_date and contract.end_date
)
order by lookup.position_code;

-- Answer: the same positions, with one group for each instead of distinct
select
    contract.position_code,
    contract.position_name
from vl.v_player_contract as contract
where (
    select calendar.as_of_date
    from vl.named_date as calendar
    where calendar.date_code = 'SETTLEMENT'
) between contract.start_date and contract.end_date
group by
    contract.position_code,
    contract.position_name
order by contract.position_code;
-- @end


-- =====================================================================
-- @exercise D04-Q05: Search staff job titles
-- @kind: read
-- @order: employer_name, staff_id
-- =====================================================================

-- @standard
select
    employer_name,
    staff_id,
    staff_name,
    job_title,
    role_code
from vl.v_staff_contract
where job_title ilike '%physio%'
  and start_date <= (
      select as_of_date
      from vl.named_date
      where date_code = 'SETTLEMENT'
  )
  and (
      end_date is null
      or end_date >= (
          select as_of_date
          from vl.named_date
          where date_code = 'SETTLEMENT'
      )
  )
order by employer_name, staff_id;
-- @end

-- @overkill
-- Step 1: how do the title search and the agreed role code compare?
select
    count(*) filter (where contract.job_title ilike '%physio%') as found_by_title,
    count(*) filter (where contract.role_code = 'physiotherapist') as found_by_role,
    count(*) filter (
        where contract.job_title ilike '%physio%'
          and contract.role_code = 'physiotherapist'
    ) as found_by_both
from vl.v_staff_contract as contract
where contract.start_date <= (
    select calendar.as_of_date
    from vl.named_date as calendar
    where calendar.date_code = 'SETTLEMENT'
)
  and (
      contract.end_date is null
      or contract.end_date >= (
          select calendar.as_of_date
          from vl.named_date as calendar
          where calendar.date_code = 'SETTLEMENT'
      )
  );

-- Step 2: how has each title been typed, and which role does it carry?
select
    contract.role_code,
    contract.job_title,
    count(*) as staff
from vl.v_staff_contract as contract
where (
    contract.job_title ilike '%physio%'
    or contract.role_code = 'physiotherapist'
)
  and contract.start_date <= (
      select calendar.as_of_date
      from vl.named_date as calendar
      where calendar.date_code = 'SETTLEMENT'
  )
  and (
      contract.end_date is null
      or contract.end_date >= (
          select calendar.as_of_date
          from vl.named_date as calendar
          where calendar.date_code = 'SETTLEMENT'
      )
  )
group by
    contract.role_code,
    contract.job_title
order by contract.role_code, contract.job_title;

-- Answer: the same search, with the title turned into lower case first
select
    contract.employer_name,
    contract.staff_id,
    contract.staff_name,
    contract.job_title,
    contract.role_code
from vl.v_staff_contract as contract
where lower(contract.job_title) like '%physio%'
  and contract.start_date <= (
      select calendar.as_of_date
      from vl.named_date as calendar
      where calendar.date_code = 'SETTLEMENT'
  )
  and (
      contract.end_date is null
      or contract.end_date >= (
          select calendar.as_of_date
          from vl.named_date as calendar
          where calendar.date_code = 'SETTLEMENT'
      )
  )
order by contract.employer_name, contract.staff_id;
-- @end
