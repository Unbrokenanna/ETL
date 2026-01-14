
/* ******************************************************************************************************************************
 * Scenario 2: Multivalued Relationships. Part 1
 * 
 * Inputs:
 *   4 target tables: 
 *     1) #dim_technician (already prepolulated)
 *     2) #dim_technician_group: table where each combination of people (each group) would have just one record 
 *     3) #bridge_technician_group: bridge table which would bound #dim_technician with #dim_technician_group
 *     4) #fact_inspection with granularity of one record per inspection.
 * 
 *   1 input table:
 *     1) staging fact-like table with inspections info. Each inspection(defined by inspection_id) is performed by a couple of employees
 *     
 ****************************************************************************************************************************** */

------------------------------------------------------------------------------------------------------------------
-- Initialization (target tables)
------------------------------------------------------------------------------------------------------------------
drop table if exists #dim_technician;
create table #dim_technician(
    employee_sk int not null identity primary key,
    employee_bk varchar(255),
    full_name  varchar(255)
);
truncate table #dim_technician;
insert into #dim_technician(employee_bk, full_name) 
values 
('uk100', 'Lori Smith'),
('uk101', 'Ivan Kohut'),
('uk102', 'Oksana Lysytsia'),
('uk103', 'Iryna Vovk'),
('uk104', 'Mag Smith'),
('uk105', 'Ivanka Kohut'),
('uk106', 'Leyla Lysytsia'),
('uk107', 'Olesia Vovk'),
('uk108', 'John Smith'),
('uk109', 'Ivan Piven'),
('uk110', 'Oksana Baran'),
('uk111', 'Iryna Zayets');

drop table if exists #dim_technician_group;
create table #dim_technician_group(
    employee_group_sk int not null identity primary key,
    group_code varchar(1024)
);

drop table if exists #bridge_technician_group;
create table #bridge_technician_group(
    employee_group_sk int,
    employee_sk int
);

drop table if exists #fact_inspection;
create table #fact_inspection(
    inspection_id int not null primary key,
    employee_group_sk int
);


------------------------------------------------------------------------------------------------------------------
-- Initialization (source data)
------------------------------------------------------------------------------------------------------------------
drop table if exists #stg_inspection;
create table #stg_inspection(
  inspection_id int not null,
  employee_bk varchar(255) not null,
  primary key (inspection_id, employee_bk)
);  
insert into #stg_inspection values
(1,'uk100'),(1,'uk101'),(2,'uk100'),(2,'uk101'),(3,'uk100'),(3,'uk101'),(3,'uk102'),(4,'uk102'),
(4,'uk103'),(4,'uk104'),(5,'uk102'),(5,'uk103'),(6,'uk105'),(6,'uk106'),(6,'uk107'),(7,'uk107'),
(7,'uk105'),(7,'uk106'),(8,'uk106'),(8,'uk107'),(8,'uk105'),(9,'uk109'),(10,'uk109'),(10,'uk110'),
(11,'uk109'),(11,'uk110'),(11,'uk111'),(12,'uk108'),(12,'uk109'),(13,'uk107'),(13,'uk108'),
(14,'uk107'),(14,'uk108'),(15,'uk108'),(15,'uk107'),(16,'uk104'),(16,'uk105'),(16,'uk106'),
(17,'uk104'),(17,'uk105'),(17,'uk106'),(18,'uk104'),(18,'uk105'),(18,'uk106'),
(19,'uk103'),(19,'uk104'),(19,'uk105');

/* ******************************************************************************************************************************
 * Exersize #2 (initial population):
 * Prepare a SQL script (sequence of SQL statements) to populate the first time all the empty target tables:
 *   1) #dim_technician_group;
 *   2) #bridge_technician_group;
 *   3) #fact_inspection;
 ****************************************************************************************************************************** */


-- 1) #dim_technician_group;
 insert into #dim_technician_group (group_code)
  select 
  	distinct string_agg(employee_bk, ', ') as group_code
  from #stg_inspection
  group by inspection_id

-- 2) #bridge_technician_group;
insert into #bridge_technician_group(employee_group_sk, employee_sk)
 select 
	g.employee_group_sk,
	t.employee_sk
 from #dim_technician_group  g  
 left join #dim_technician   t  on charindex(t.employee_bk, g.group_code)>=1;

--  3) #fact_inspection;
with inspection_from_stage as (
	select  s.inspection_id, 
			string_agg(s.employee_bk, ', ') as group_code
	from #stg_inspection s
	group by s.inspection_id
	)
insert into #fact_inspection(inspection_id, employee_group_sk) 
select i.inspection_id,
       tg.employee_group_sk
from inspection_from_stage i
join #dim_technician_group    tg on tg.group_code = i.group_code;


-- select * from  #dim_technician_group;

-- select * from  #bridge_technician_group; 

-- select * from  #dim_technician_group;

-- select * from  #fact_inspection;

/* ******************************************************************************************************************************
 * Scenario 3: Multivalued Relationships. Part 2
 * 
 * Incremental data processing. After the initial data population the new portion of the source data has been arrived.
 * The requirements are to incrementally merge this data into the target tables.
 *     
 ****************************************************************************************************************************** */

/* ******************************************************************************************************************************
-- New portion of the source data
****************************************************************************************************************************** */
insert into #stg_inspection values
(21,'uk102'),(21,'uk103'),
(22,'uk107'),(22,'uk106'),(22,'uk105'),
(23,'uk103'),(23,'uk104'),(23,'uk105'),
(24,'uk100'),(24,'uk105'),
(25,'uk100'),(25,'uk103'),(25,'uk111'),
(26,'uk100'),(26,'uk105'),
(27,'uk100'),(27,'uk103'),(27,'uk111');

/* ******************************************************************************************************************************
 * Exersize #3 (incremental processing):
 * Prepare a SQL script (sequence of SQL statements) to merge the new portion of the data into the target table:
 *   1) #dim_technician_group;
 *   2) #bridge_technician_group;
 *   3) #fact_inspection;
 ****************************************************************************************************************************** */


-- 1) #dim_technician_group;
with groups_from_stage as (
	select distinct string_agg(employee_bk, ', ') as group_code
	from #stg_inspection
	group by inspection_id
)
merge #dim_technician_group d
using groups_from_stage s
  on d.group_code = s.group_code
 when not matched then
 insert (group_code)
 values (s.group_code);

-- 2) #bridge_technician_group;
with bridge_from_stage as (
	select g.employee_group_sk,
		   t.employee_sk
	from #dim_technician_group  g  
	left join #dim_technician   t  on charindex(t.employee_bk, g.group_code)>=1
)
merge #bridge_technician_group b
using bridge_from_stage  bs 
   on bs.employee_group_sk = b.employee_group_sk
when not matched then 
insert (employee_group_sk, employee_sk)
values (bs.employee_group_sk, bs.employee_sk);

--  3) #fact_inspection;
with inspection_from_stage as (
	select  s.inspection_id, 
			string_agg(s.employee_bk, ', ') as group_code
	from #stg_inspection s
	group by s.inspection_id
	), 
  inspection_grouped as(
	select i.inspection_id,
       	   tg.employee_group_sk
from inspection_from_stage i
join #dim_technician_group    tg on tg.group_code = i.group_code
)
merge #fact_inspection fi
using inspection_grouped ig
    on ig.inspection_id = fi.inspection_id
when not matched then
insert (inspection_id, employee_group_sk)
values (ig.inspection_id, ig.employee_group_sk);


-- select * from  #bridge_technician_group; 
-- select * from  #dim_technician_group;
-- select * from  #fact_inspection;
