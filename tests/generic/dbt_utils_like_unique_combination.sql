{# same idea as dbt_utils.unique_combination_of_columns, without pulling in a package #}
{% test dbt_utils_like_unique_combination(model, columns) %}
select {{ columns | join(', ') }}, count(*) as n
from {{ model }}
group by {{ columns | join(', ') }}
having count(*) > 1
{% endtest %}
