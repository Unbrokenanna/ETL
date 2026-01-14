/* ******************************************************************************************************************************
 * 
 * Scenario 1: SCD1 and SCD2 incremental data processing
 *     
 ****************************************************************************************************************************** */

------------------------------------------------------------------------------------------------------------------
-- Initialization
------------------------------------------------------------------------------------------------------------------
drop table if exists #dim_customer;

create table #dim_customer(
    customer_sk int not null identity primary key,
    customer_bk varchar(255),
    full_name  varchar(255),   -- SCD1 attribure
    country varchar(255),      -- SCD2 attribure
    state_region varchar(255), -- SCD2 attribure
    valid_from datetime2,
    valid_to datetime2
);

truncate table #dim_customer;
insert into #dim_customer(customer_bk, full_name, country, state_region, valid_from, valid_to) 
values 
('us101', 'Lori Smith', 'US', 'Texas', '1900-01-01','9999-12-31 23:59:59'),
('uk101', 'Ivan Kohut', 'Ukraine', 'Lviv', '1900-01-01','2020-10-31 23:59:59'),
('uk101', 'Ivan Kohut', 'Ukraine', 'Kyiv', '2020-11-01','9999-12-31 23:59:59'),
('uk102', 'Oksana Lysytsia', 'Ukraine', 'Ternopil', '1900-01-01','9999-12-31 23:59:59'),
('uk103', 'Iryna Vovk', 'Ukraine', 'Ivano-Frankivsk', '1900-01-01','9999-12-31 23:59:59');


drop table if exists #stg_customer;
create table #stg_customer(
    customer_bk varchar(255) primary key,
    full_name  varchar(255),
    country varchar(255),
    state_region varchar(255)
);
truncate table #stg_customer;
insert into #stg_customer(customer_bk, full_name, country, state_region) 
values 
('us101', 'Lorelei Smith', 'US', 'Texas'), 
('us102', 'Chris Black', 'US', 'California'),
('uk101', 'Ivan Kohut-Baran', 'Ukraine', 'Irpin'),
('uk102', 'Oksana Lysytsia-Vovk', 'Ukraine', 'Ternopil'),
('uk103', 'Iryna Vovk', 'Ukraine', 'Ivano-Frankivsk');



/* ******************************************************************************************************************************
 * Exersize #1:
 * Prepare a SQL script (sequence of SQL statements) to implement the merging of the #stg_customer (increment of the customer data) 
 * into the target #dim_customer dimension table  
 ****************************************************************************************************************************** */

declare @NewValidTo  datetime2(3) = '9999-12-31 23:59:59.000',
        @CurrentDate datetime2(3) = SYSUTCDATETIME();

merge #dim_customer as tgt
using #stg_customer as src
      on tgt.customer_bk = src.customer_bk 
      and @CurrentDate between tgt.valid_from and tgt.valid_to
 when matched 
 and (
      tgt.country <> src.country 
      or tgt.state_region <> src.state_region
 )then
   update set
    tgt.valid_to = @CurrentDate
   
 when not matched by target then
 insert(customer_bk,
 		full_name, 
 		country,
 		state_region, 
 		valid_from,
 		valid_to
 ) values(
        src.customer_bk,
 		src.full_name, 
 		src.country,
 		src.state_region,
 		@CurrentDate,
 		@NewValidTo
 );

    -- insert new values for SCD2

    insert into #dim_customer (customer_bk, full_name, country, state_region, valid_from, valid_to)
    select src.customer_bk, 
           src.full_name,
           src.country,
           src.state_region,
           @CurrentDate,
           @NewValidTo
    from #stg_customer src
    join #dim_customer tgt on tgt.customer_bk = src.customer_bk and tgt.valid_to = @CurrentDate;
    
    -- update values for SCD1
    update  tgt
    set
      tgt.full_name  = src.full_name
      from #dim_customer tgt
      join #stg_customer src on tgt.customer_bk = src.customer_bk and tgt.country = src.country and tgt.state_region = src.state_region
      where @CurrentDate < tgt.valid_to and tgt.full_name <> src.full_name;
    
    --select * from #dim_customer;  
