@AccessControl.authorizationCheck: #CHECK
@EndUserText.label: 'AI Bridge Pilot: Demo Orders'
define view entity ZC_AIB_DemoOrder
  as select from zaib_demo_order
{
  key sales_order    as SalesOrder,
      sales_org      as SalesOrganization,
      sold_to_party  as SoldToParty,
      order_date     as OrderDate,
      -- the raw value always has two decimals, for JPY it would be wrong by a factor of 100
      cast( curr_to_decfloat_amount( net_amount ) as abap.dec( 23, 3 ) ) as NetAmount,
      currency       as Currency,
      process_status as ProcessStatus
}
