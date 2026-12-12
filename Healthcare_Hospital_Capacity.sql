Drop table  if exists Healthcare;
create table Healthcare ( 
date Date ,
state varchar(100),
inpatient_beds int,
inpatient_beds_used int,
inpatient_beds_used_covid int,
inpatient_beds_coverage int,
inpatient_beds_used_coverage int,
inpatient_beds_used_covid_coverage int,
total_staffed_adult_icu_beds int,
staffed_adult_icu_bed_occupancy int,
total_staffed_adult_icu_beds_coverage int,
staffed_adult_icu_bed_occupancy_coverage int,
critical_staffing_shortage_today_yes int,
critical_staffing_shortage_today_no int,
critical_staffing_shortage_today_not_reported int,
previous_day_admission_adult_covid_confirmed int,
previous_day_admission_adult_covid_confirmed_coverage int )
;


copy Healthcare
from 'C:\Users\hp\Downloads\CSV for SQL\Healthcare_Hospital_Capacity.csv'
delimiter ','
csv header;

Select * from Healthcare;


--1) Which jurisdictions had the highest inpatient occupancy at comparable dates?
select date,state, round(max(inpatient_beds_used*100.0/nullif(inpatient_beds,0)),2)
		as "highest_inpatient_occupancy (%)", 
inpatient_beds_coverage, inpatient_beds_used_coverage
from Healthcare
group by date, state ,inpatient_beds_coverage, inpatient_beds_used_coverage 
order by date, "highest_inpatient_occupancy (%)" desc;


--2) How did adult ICU occupancy change across the available years?   
select  extract(year from date) as year,      
sum(total_staffed_adult_icu_beds) as total_icu_beds , 
sum(staffed_adult_icu_bed_occupancy) as icu_bed_occupancy,
round(sum(staffed_adult_icu_bed_occupancy)*100.0/nullif(sum(total_staffed_adult_icu_beds),0),2) 
		as "adult_ICU_occupancy (%)"
from Healthcare                                 
group by year
order by year ; 


--3) Which seasonal peaks appear in COVID occupied beds?     
select to_char(date, 'Month') as "Month", date_part('year', date) as Year , 
sum(inpatient_beds_used_covid) as covid_used 
from Healthcare
group by  year, "Month" , extract(month from date)
order by  year, extract(month from date) , covid_used desc;



****************************************************************************************************
--4) Which jurisdictions reported the most frequent staffing shortages?
select state , sum(critical_staffing_shortage_today_yes) as staff_shortage  
from healthcare
group by state
order by staff_shortage desc ;


************************************************************************************************************
-- 5) Do Saturday adult COVID admissions move with occupied COVID beds?
-------- table has only sunday date records --- 
DROP view if exists sun_beds ;
create view sun_beds as SELECT
    state,
    EXTRACT(YEAR FROM date) AS year,
    TO_CHAR(date, 'Mon') AS month,
    date ,
    previous_day_admission_adult_covid_confirmed AS saturday_admissions,
	inpatient_beds_used_covid AS sunday_occupied_beds	
From healthcare
WHERE EXTRACT(DOW FROM date) = 0
ORDER BY date, state;

SELECT
    state,
    round(CORR(saturday_admissions, sunday_occupied_beds)::numeric,2) AS correlation,
	case
		when CORR(saturday_admissions, sunday_occupied_beds) >0 then 'Positive'
		when CORR(saturday_admissions, sunday_occupied_beds) = 0 then 'No linear correlation'
		when CORR(saturday_admissions, sunday_occupied_beds) < 0 then 'Negative'
		else 'Undefined'	
	End as Correlation_Interpretation 
FROM sun_beds
GROUP BY state;



****************************************************************************************************
'6) How does adult ICU bed utilization vary across states month by month and year by year, 
and which states record the highest utilization during each month?'

select  state ,extract (year from date) as year, extract(month from date) as month,
	sum(total_staffed_adult_icu_beds) as total_adult_icu,
	sum(staffed_adult_icu_bed_occupancy) as adult_icu_occupancy,
  round(sum(staffed_adult_icu_bed_occupancy)*100.0/sum(total_staffed_adult_icu_beds),2)||'%'
	as icu_bed_utilization
from healthcare
group by state, extract (year from date), extract(month from date)
order by  year , month , icu_bed_utilization desc



***************************************************************************************************************
-- 7) How much do reporting-coverage mismatches change occupancy results?

with matched as (select'matched_coverage' as result , count(*), 
round(sum(inpatient_beds_used)*100.0/sum(inpatient_beds),2)||'%' as occupancy
from Healthcare
where 
inpatient_beds_coverage = inpatient_beds_used_coverage ),

unmatched as (select 'unmatched_coverage' as result  , count(*),
round(sum(inpatient_beds_used)*100.0/sum(inpatient_beds),2)||'%' as occupancy
from Healthcare
where 
inpatient_beds_coverage <> inpatient_beds_used_coverage )

select 'all_records' as result , count(*), 
round(sum(inpatient_beds_used)*100.0/sum(inpatient_beds),2)||'%' as occupancy
from Healthcare 

union all
select * from matched 

union all
select * from unmatched ;



*****************************************************************************************************************
-- 8) How different is early-2024 (jan to april) demand from the same 2023 sundays?
with sunday_demand as (
select  extract (year from date) as year, 
        to_char(date , 'Mon') as month,
		date, state,
	    sum(inpatient_beds_used) as demand,
		row_number() over (partition by state, extract (year from date) ,
            			                extract (month from date)
						   order by state,date) as sunday_number						

from healthcare
where extract (year from date) in (2023,2024) 
and extract (month from date) between 1 and 4
and extract (dow from date) = 0

group by year, month,date , state
order by state, date
)

select  d24.state, d24.month, d24.sunday_number, d24.demand as demand_2024, 
		d23.demand as "2023_demand",
		d24.demand - d23.demand as sunday_demand_difference
from sunday_demand d24
join sunday_demand d23
on d24.month = d23.month and  d24.sunday_number = d23.sunday_number
   and d24.state = d23.state
where d24.year = 2024 
and d23.year = 2023





