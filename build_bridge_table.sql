/* ******************************************************************************************************************************
 * Scenario 4: Build a special bridge table for the organization structure (using Closure table approach)
 * 
 * Inputs:
 *   2 target tables: 
 *     1) #dim_employee (already prepolulated)
 *     2) #bridge_employee_hierachy table where hierarchical data should be populate according to Closure table approach  
 * 
 *   1 input table:
 *     1) #stg_employee table where each record contains parent_id
 *     
 ****************************************************************************************************************************** */

------------------------------------------------------------------------------------------------------------------
-- Initialization (target tables)
------------------------------------------------------------------------------------------------------------------
drop table if exists #dim_employee;
create table #dim_employee(
    employee_sk int not null identity primary key,
    employee_bk varchar(255),
    full_name  varchar(255)
);
truncate table #dim_employee;
insert into #dim_employee(employee_bk, full_name) 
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

drop table if exists #bridge_employee_hierachy;
create table #bridge_employee_hierachy(
    ancestor_employee_sk int not null,
    descendant_employee_sk int not null,
    depth_from_parent int,
    is_leaf bit,
    primary key (ancestor_employee_sk,descendant_employee_sk)
);


------------------------------------------------------------------------------------------------------------------
-- Initialization (target tables)
------------------------------------------------------------------------------------------------------------------
drop table if exists #stg_employee;
create table #stg_employee(
    employee_bk varchar(255) not null primary key,
    full_name  varchar(255),
    parent_bk varchar(255)
);

truncate table #stg_employee;
insert into #stg_employee(employee_bk, full_name, parent_bk) 
values 
('uk100', 'Lori Smith',null),
('uk101', 'Ivan Kohut','uk100'),
('uk102', 'Oksana Lysytsia','uk100'),
('uk103', 'Iryna Vovk','uk101'),
('uk104', 'Mag Smith','uk101'),
('uk105', 'Ivanka Kohut','uk102'),
('uk106', 'Leyla Lysytsia','uk102'),
('uk107', 'Olesia Vovk','uk104'),
('uk108', 'John Smith','uk104'),
('uk109', 'Ivan Piven','uk107'),
('uk110', 'Oksana Baran','uk108'),
('uk111', 'Iryna Zayets','uk109');


/* ******************************************************************************************************************************
 * Exersize #4 (build hierarchy bridge table):
 * Prepare a SQL script (sequence of SQL statements) to build the #bridge_employee_hierachy table according to closure table algorithm
 ****************************************************************************************************************************** */
/*
'uk100'
    'uk101'
        'uk103'
        'uk104'
            'uk107'
                'uk109'
                    'uk111'
            'uk108'
                'uk110'
    'uk102'
        'uk105'
        'uk106'
*/


truncate table #bridge_employee_hierachy;

-- 1) Leaf detection (based on staging parent relationships)
with child_counts as (
    select
        s.parent_bk as employee_bk,
        count(*) as child_cnt
    from #stg_employee s
    where s.parent_bk is not null
    group by s.parent_bk
),
is_leaf as (
    select
        s.employee_bk,
        cast(case when cc.child_cnt is null then 1 else 0 end as bit) as is_leaf
    from #stg_employee s
    left join child_counts cc
        on cc.employee_bk = s.employee_bk
),

-- 2) Build closure pairs in business keys (BK) first
closure as (
    select
        s.employee_bk  as ancestor_bk,
        s.employee_bk  as descendant_bk,
        0              as depth_from_parent
    from #stg_employee s

    union all

    select
        p.parent_bk    as ancestor_bk,
        c.descendant_bk,
        c.depth_from_parent + 1
    from closure c
    join #stg_employee p
        on p.employee_bk = c.ancestor_bk
    where p.parent_bk is not null
)

-- 3) Insert into bridge using SKs from dim
insert into #bridge_employee_hierachy (ancestor_employee_sk, descendant_employee_sk, depth_from_parent, is_leaf)
select
    prnt.employee_sk as ancestor_employee_sk,
    chld.employee_sk as descendant_employee_sk,
    c.depth_from_parent,
    il.is_leaf
from closure c
join #dim_employee prnt
    on prnt.employee_bk = c.ancestor_bk
join #dim_employee chld
    on chld.employee_bk = c.descendant_bk
join is_leaf il
    on il.employee_bk = c.descendant_bk

select
    prnt.employee_bk as ancestor_bk,
    chld.employee_bk as descendant_bk,
    b.depth_from_parent,
    b.is_leaf
from #bridge_employee_hierachy b
join #dim_employee prnt on prnt.employee_sk = b.ancestor_employee_sk
join #dim_employee chld on chld.employee_sk = b.descendant_employee_sk
order by ancestor_bk, depth_from_parent, descendant_bk;
