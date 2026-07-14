import re
import os

def process_file(filepath):
    if not os.path.exists(filepath):
        print(f'{filepath} does not exist')
        return

    with open(filepath, 'r', encoding='utf-8') as f:
        content = f.read()

    # Add import if needed
    if 'app_localizations.dart' not in content:
        # insert after the first import
        content = re.sub(r'^(import .*?;)', r'\1\nimport \'package:inventory_management_system/l10n/app_localizations.dart\';', content, count=1, flags=re.MULTILINE)

    def loc(key, fallback):
        # Escape the fallback single quotes
        fallback_escaped = fallback.replace("'", "\\'")
        return f"(AppLocalizations.of(context)?.{key} ?? '{fallback_escaped}')"

    replacements = [
        ("'New Sale'", loc('newSale', 'New Sale')),
        ("'New Purchase'", loc('newPurchase', 'New Purchase')),
        ("'Sale'", loc('sale', 'Sale')),
        ("'Purchase'", loc('purchase', 'Purchase')),
        ("'Transaction Date'", loc('transactionDate', 'Transaction Date')),
        ("'Reserve product (deliver later)'", loc('reserveProduct', 'Reserve product (deliver later)')),
        (
            "'Products will be recorded as reserved. Stock won\\'t be locked or deducted until you release it later.'",
            loc('reserveProductDesc', "Products will be recorded as reserved. Stock won't be locked or deducted until you release it later.")
        ),
        ("'Bill Number'", loc('billNumber', 'Bill Number')),
        ("'Batch Number'", loc('batchNumber', 'Batch Number')),
        ("'Products Total: '", f"{loc('productsTotal', 'Products Total')} + ': '"),
        ("'Charges: '", f"{loc('charges', 'Charges')} + ': '"),
        ("'Grand Total: '", f"{loc('grandTotal', 'Grand Total')} + ': '"),
        ("'Remaining: '", f"{loc('remaining', 'Remaining')} + ': '"),
        ("'Save Transaction'", loc('saveTransaction', 'Save Transaction')),
        ("'Select customer or supplier'", loc('selectCustomerOrSupplier', 'Select customer or supplier')),
        ("'Bill number is required'", loc('billNumberRequired', 'Bill number is required')),
        ("'Batch number is required'", loc('batchNumberRequired', 'Batch number is required')),
        ("'Add at least one product'", loc('addAtLeastOneProduct', 'Add at least one product')),
        ("'Invalid product, quantity, or price'", loc('invalidProductQtyOrPrice', 'Invalid product, quantity, or price')),
        ("'Select batch for all products'", loc('selectBatchForAllProducts', 'Select batch for all products')),
        ("'Sale reserved successfully'", loc('saleReservedSuccessfully', 'Sale reserved successfully')),
        ("'Transaction saved successfully'", loc('transactionSavedSuccessfully', 'Transaction saved successfully')),
        ("'Payment Method'", loc('paymentMethod', 'Payment Method')),
        ("'Transport Charges'", loc('transportCharges', 'Transport Charges')),
        ("'Labour Charges'", loc('labourCharges', 'Labour Charges')),
        ("'Select Product'", loc('selectProduct', 'Select Product')),
        ("'Select Batch'", loc('selectBatch', 'Select Batch')),
        ("'Paid Amount'", loc('paidAmount', 'Paid Amount')),
        ("'Add Customer'", loc('addCustomer', 'Add Customer')),
        ("'Add Supplier'", loc('addSupplier', 'Add Supplier')),
        ("'Enter customer / supplier name'", loc('enterCustomerSupplierName', 'Enter customer / supplier name')),
        ("'Enter business or shipping address'", loc('enterBusinessShippingAddress', 'Enter business or shipping address')),
        ("'already exists'", loc('alreadyExists', 'already exists')),
        ("'Product Name'", loc('productName', 'Product Name')),
        ("'Unit'", loc('unit', 'Unit')),
        ("'Sale Price'", loc('salePrice', 'Sale Price')),
        ("'Buy Price'", loc('buyPrice', 'Buy Price')),
        ("'Edit Transaction'", loc('editTransaction', 'Edit Transaction')),
        ("'Transaction updated successfully'", loc('transactionUpdatedSuccessfully', 'Transaction updated successfully')),
        ("'Sale / Purchase'", loc('salePurchase', 'Sale / Purchase')),
        ("'Party Details'", loc('partyDetails', 'Party Details')),
        ("'Invoice Items'", loc('invoiceItems', 'Invoice Items')),
        ("'Add New Product'", loc('addNewProduct', 'Add New Product')),
        ("'Update Transaction'", loc('updateTransaction', 'Update Transaction')),
        ("'New Transaction'", loc('newTransaction', 'New Transaction')),
        ("'Customer'", loc('customer', 'Customer')),
        ("'Supplier'", loc('supplier', 'Supplier')),
        ("'Qty'", loc('qty', 'Qty')),
        ("'Price'", loc('price', 'Price')),
    ]

    for old, new in replacements:
        content = content.replace(old, new)

    with open(filepath, 'w', encoding='utf-8') as f:
        f.write(content)
    print(f'Processed {filepath}')

process_file('lib/presentation/screens/transactions/transaction_screen.dart')
process_file('lib/presentation/screens/transaction_edit_screen.dart')
