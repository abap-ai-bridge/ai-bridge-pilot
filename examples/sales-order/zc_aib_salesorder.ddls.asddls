@AccessControl.authorizationCheck: #CHECK
@EndUserText.label: 'AI Bridge Pilot: Sales Orders'
define view entity ZC_AIB_SalesOrder
  as select from I_SalesOrder
{
  key SalesOrder,
      SalesOrderType,
      SalesOrganization,
      DistributionChannel,
      OrganizationDivision,
      SoldToParty,
      SalesOrderDate,
      PurchaseOrderByCustomer,
      -- the raw value always has two decimals, for JPY it would be wrong by a factor of 100
      cast( curr_to_decfloat_amount( TotalNetAmount ) as abap.dec( 23, 3 ) ) as NetAmount,
      TransactionCurrency,
      OverallSDProcessStatus
}
