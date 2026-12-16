{#
  Normalise a city name: remove accents, lower case, trim, and cut off state
  suffixes typed into the city field ("sao paulo - sp", "pinhais/pr",
  "rio de janeiro, rio de janeiro, brasil"). Values that are not a city name
  at all (an email address, a number) become NULL. Two abbreviations are expanded.
#}
{% macro clean_city(column) -%}
    {%- set base -%}
        lower(trim(regexp_replace(
            translate(replace({{ column }}, '´', ''''),
                'áàâãäéèêëíìîïóòôõöúùûüçÁÀÂÃÄÉÈÊËÍÌÎÏÓÒÔÕÖÚÙÛÜÇ',
                'aaaaaeeeeiiiiooooouuuucAAAAAEEEEIIIIOOOOOUUUUC'),
            '\s*([/\\,(]|\s-\s).*$', '')))
    {%- endset -%}
    case
        when {{ base }} = 'sp' then 'sao paulo'
        when {{ base }} = 'sbc' then 'sao bernardo do campo'
        when {{ base }} !~ '^[a-z][a-z '' -]*$' then null
        else {{ base }}
    end
{%- endmacro %}
