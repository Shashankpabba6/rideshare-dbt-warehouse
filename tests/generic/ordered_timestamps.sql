{# every non-null timestamp in `columns` must be >= the previous one #}
{% test ordered_timestamps(model, columns) %}
select * from {{ model }}
where
{%- for i in range(1, columns | length) %}
    ({{ columns[i] }} is not null and {{ columns[i-1] }} is not null and {{ columns[i] }} < {{ columns[i-1] }})
    {%- if not loop.last %} or{% endif %}
{%- endfor %}
{% endtest %}
