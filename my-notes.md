Draft of database normalisation



transactions

* id
* date
* payment method  (could be Enum or separate table of supported payments and linked as foreign key)
* total line price (as a calculated value)
* customer\_id (foreign key)
* branch\_id (foreign key)
* pharmacist\_id (foreign key) - could store it to link each pharmacist to the transactions they issue, whether for tracking/logging or commissions.



branches:

* id
* name
* address



pharmacists

* id
* name
* branch\_id (as a foreign key linking each pharmacist to the branch they work at?)



customers

* id
* name
* phone



products

* id
* name
* unit price
* product\_category (foreign key)



categories

* id
* name



payment methods

* id
* name



order items (join table)

* product id (foreign key)
* unit price at sale
* quantity sold
* total line price

