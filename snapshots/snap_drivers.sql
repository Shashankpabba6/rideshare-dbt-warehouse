{% snapshot snap_drivers %}
{{
    config(
        unique_key='driver_id',
        strategy='check',
        check_cols=['city_id', 'vehicle_type', 'rating_tier', 'is_active'],
        invalidate_hard_deletes=True,
    )
}}
select * from {{ ref('stg_drivers') }}
{% endsnapshot %}
