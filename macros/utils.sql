{% macro safe_divide(num, den) -%}
    ({{ num }}) / nullif(({{ den }}), 0)
{%- endmacro %}

{% macro seconds_between(a, b) -%}
    date_diff('second', {{ a }}, {{ b }})
{%- endmacro %}
