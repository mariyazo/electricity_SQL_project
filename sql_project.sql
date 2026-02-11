use electricity_project;

select count(*) from environmental_data;


-- task 1
update billing_info 
SET 
    payment_status = CASE
        WHEN cost_usd > 200 THEN 'high'
        WHEN cost_usd BETWEEN 100 AND 200 THEN 'medium'
        ELSE 'low'
    END;
    
select * from billing_info;

-- task 2  
-- Project Task 2: (Using Group by) For each household, show the monthly electricity usage, rank of usage within each year, and classify usage level.  
    SELECT 
    household_id,
    YEAR(billing_cycle) AS year,
    MONTHNAME(billing_cycle) AS month,
    SUM(total_kwh) AS total_kwh,

    RANK() OVER (
        PARTITION BY household_id, YEAR(billing_cycle)
        ORDER BY SUM(total_kwh) DESC
    ) AS usage_rank,

    CASE 
        WHEN SUM(total_kwh) > 500 THEN 'High'
        ELSE 'Low'
    END AS usage_level

FROM billing_info
GROUP BY 
    household_id,
    YEAR(billing_cycle),
    MONTH(billing_cycle),
    MONTHNAME(billing_cycle);
    
    
-- task 3    
    SELECT 
    household_id,
    SUM(CASE WHEN MONTH = 'jan' THEN total_kwh ELSE 0 END) AS January,
    SUM(CASE WHEN MONTH = 'feb' THEN total_kwh ELSE 0 END) AS February,
    SUM(CASE WHEN MONTH ='mar' THEN total_kwh ELSE 0 END) AS March
FROM billing_info
GROUP BY household_id;

-- task 4
SELECT 
    hi.household_id,
    hi.city,
    (
        SELECT AVG(monthly_usage)
        FROM (
            SELECT 
                SUM(total_kwh) AS monthly_usage
            FROM billing_info bi
            WHERE bi.household_id = hi.household_id
            GROUP BY YEAR, MONTH
        ) AS monthly_totals
    ) AS avg_monthly_kwh
FROM household_info hi;


-- task 5
select
    appliance_usage.household_id,
    appliance_usage.kwh_usage_AC,
    (
        select environmental_data.avg_outdoor_temp
        from environmental_data
        where environmental_data.household_id = appliance_usage.household_id) as outdoor_temperature
from appliance_usage
where appliance_usage.kwh_usage_AC > 100;




-- task 6
delimiter //
create procedure bill_region(in region_name varchar(100))
begin
select * from household_info where household_id in(select household_id from billing_info
where region = region_name);
end //
delimiter ;
 call bill_region('east');
select * from household_info;



-- task 7
DELIMITER //
CREATE PROCEDURE Get_Total_Usage(IN householdId varchar(20), INOUT total_Usage double)
BEGIN
    SELECT SUM(cost_usd)
    INTO total_Usage
    FROM BILLING_INFO
    WHERE household_id = householdId;
END//
DELIMITER ;

CALL Get_Total_Usage('H0998', @total_usage);
SELECT @total_usage as total_household_usage;



-- task 8
delimiter //
create trigger before_billing_insert before insert on billing_info for each row
BEGIN
    SET NEW.cost_usd = NEW.total_kwh * NEW.rate_per_kwh; -- (we assume cost_usd = total_kwh + rate per kwh)
END//
delimiter ;
show triggers;


-- task 9
delimiter //

create trigger billing_info_after_insert after insert on billing_info for each row
begin
    declare kwh_per_occupant decimal(10,2);
    declare v_house_sqft decimal(10,2);
    declare v_num_occupants int;
    declare kwh_per_sqft decimal(10,2);
    declare c_usage_category varchar(20);

    SELECT
        num_occupants
    INTO v_num_occupants FROM
        household_info
    WHERE
        household_id = new.household_id;

    SELECT
        floor_area_sqft
    INTO v_house_sqft FROM
        household_info
    WHERE
        household_id = NEW.household_id;

    if v_num_occupants is not null and v_num_occupants > 0 then
        set kwh_per_occupant = new.total_kwh / v_num_occupants;
    end if;

    if v_house_sqft is not null and v_house_sqft > 0 then
        set kwh_per_sqft = new.total_kwh / v_house_sqft;
    end if;

    if new.total_kwh > 600 then
        set c_usage_category = 'High';
    else
        set c_usage_category = 'Moderate';
    end if;

    insert into calculated_metrics (household_id, kwh_per_occupant, kwh_per_sqft, usage_category)
    values (new.household_id, kwh_per_occupant, kwh_per_sqft, c_usage_category);

end //
delimiter ;