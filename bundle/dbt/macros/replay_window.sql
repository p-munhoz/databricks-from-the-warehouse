{% macro replay_window(column) -%}
  {%- set day = modules.datetime.datetime.strptime(var('run_date', '2024-06-01'), '%Y-%m-%d').date() -%}
  {{ column }} BETWEEN date_sub(DATE '{{ day }}', 6) AND DATE '{{ day }}'
{%- endmacro %}
