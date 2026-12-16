{% macro brazil_region(state) -%}
    case
        when {{ state }} in ('SP', 'RJ', 'MG', 'ES') then 'Southeast'
        when {{ state }} in ('PR', 'SC', 'RS') then 'South'
        when {{ state }} in ('DF', 'GO', 'MT', 'MS') then 'Central-West'
        when {{ state }} in ('BA', 'SE', 'AL', 'PE', 'PB', 'RN', 'CE', 'PI', 'MA') then 'Northeast'
        when {{ state }} in ('AM', 'RR', 'AP', 'PA', 'TO', 'RO', 'AC') then 'North'
        else 'Unknown'
    end
{%- endmacro %}
