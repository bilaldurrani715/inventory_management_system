import 'dart:async';

import 'package:flutter/foundation.dart';
import 'package:flutter/widgets.dart';
import 'package:flutter_localizations/flutter_localizations.dart';
import 'package:intl/intl.dart' as intl;

import 'app_localizations_en.dart';
import 'app_localizations_ur.dart';

// ignore_for_file: type=lint

/// Callers can lookup localized strings with an instance of AppLocalizations
/// returned by `AppLocalizations.of(context)`.
///
/// Applications need to include `AppLocalizations.delegate()` in their app's
/// `localizationDelegates` list, and the locales they support in the app's
/// `supportedLocales` list. For example:
///
/// ```dart
/// import 'l10n/app_localizations.dart';
///
/// return MaterialApp(
///   localizationsDelegates: AppLocalizations.localizationsDelegates,
///   supportedLocales: AppLocalizations.supportedLocales,
///   home: MyApplicationHome(),
/// );
/// ```
///
/// ## Update pubspec.yaml
///
/// Please make sure to update your pubspec.yaml to include the following
/// packages:
///
/// ```yaml
/// dependencies:
///   # Internationalization support.
///   flutter_localizations:
///     sdk: flutter
///   intl: any # Use the pinned version from flutter_localizations
///
///   # Rest of dependencies
/// ```
///
/// ## iOS Applications
///
/// iOS applications define key application metadata, including supported
/// locales, in an Info.plist file that is built into the application bundle.
/// To configure the locales supported by your app, you’ll need to edit this
/// file.
///
/// First, open your project’s ios/Runner.xcworkspace Xcode workspace file.
/// Then, in the Project Navigator, open the Info.plist file under the Runner
/// project’s Runner folder.
///
/// Next, select the Information Property List item, select Add Item from the
/// Editor menu, then select Localizations from the pop-up menu.
///
/// Select and expand the newly-created Localizations item then, for each
/// locale your application supports, add a new item and select the locale
/// you wish to add from the pop-up menu in the Value field. This list should
/// be consistent with the languages listed in the AppLocalizations.supportedLocales
/// property.
abstract class AppLocalizations {
  AppLocalizations(String locale)
    : localeName = intl.Intl.canonicalizedLocale(locale.toString());

  final String localeName;

  static AppLocalizations? of(BuildContext context) {
    return Localizations.of<AppLocalizations>(context, AppLocalizations);
  }

  static const LocalizationsDelegate<AppLocalizations> delegate =
      _AppLocalizationsDelegate();

  /// A list of this localizations delegate along with the default localizations
  /// delegates.
  ///
  /// Returns a list of localizations delegates containing this delegate along with
  /// GlobalMaterialLocalizations.delegate, GlobalCupertinoLocalizations.delegate,
  /// and GlobalWidgetsLocalizations.delegate.
  ///
  /// Additional delegates can be added by appending to this list in
  /// MaterialApp. This list does not have to be used at all if a custom list
  /// of delegates is preferred or required.
  static const List<LocalizationsDelegate<dynamic>> localizationsDelegates =
      <LocalizationsDelegate<dynamic>>[
        delegate,
        GlobalMaterialLocalizations.delegate,
        GlobalCupertinoLocalizations.delegate,
        GlobalWidgetsLocalizations.delegate,
      ];

  /// A list of this localizations delegate's supported locales.
  static const List<Locale> supportedLocales = <Locale>[
    Locale('en'),
    Locale('ur'),
  ];

  /// No description provided for @dashboard.
  ///
  /// In en, this message translates to:
  /// **'Dashboard'**
  String get dashboard;

  /// No description provided for @products.
  ///
  /// In en, this message translates to:
  /// **'Products'**
  String get products;

  /// No description provided for @parties.
  ///
  /// In en, this message translates to:
  /// **'Parties'**
  String get parties;

  /// No description provided for @newTransaction.
  ///
  /// In en, this message translates to:
  /// **'New Transaction'**
  String get newTransaction;

  /// No description provided for @cashBook.
  ///
  /// In en, this message translates to:
  /// **'Cash Book'**
  String get cashBook;

  /// No description provided for @directSales.
  ///
  /// In en, this message translates to:
  /// **'Direct Sales'**
  String get directSales;

  /// No description provided for @reservedStock.
  ///
  /// In en, this message translates to:
  /// **'Reserved Stock'**
  String get reservedStock;

  /// No description provided for @expenses.
  ///
  /// In en, this message translates to:
  /// **'Expenses'**
  String get expenses;

  /// No description provided for @reports.
  ///
  /// In en, this message translates to:
  /// **'Reports'**
  String get reports;

  /// No description provided for @settings.
  ///
  /// In en, this message translates to:
  /// **'Settings'**
  String get settings;

  /// No description provided for @addNewBusiness.
  ///
  /// In en, this message translates to:
  /// **'Add New Business'**
  String get addNewBusiness;

  /// No description provided for @language.
  ///
  /// In en, this message translates to:
  /// **'Language'**
  String get language;

  /// No description provided for @syncing.
  ///
  /// In en, this message translates to:
  /// **'Syncing...'**
  String get syncing;

  /// No description provided for @changesPending.
  ///
  /// In en, this message translates to:
  /// **'Changes Pending'**
  String get changesPending;

  /// No description provided for @syncError.
  ///
  /// In en, this message translates to:
  /// **'Sync Error'**
  String get syncError;

  /// No description provided for @cloudBackedUp.
  ///
  /// In en, this message translates to:
  /// **'Cloud Backed Up'**
  String get cloudBackedUp;

  /// No description provided for @home.
  ///
  /// In en, this message translates to:
  /// **'Home'**
  String get home;

  /// No description provided for @items.
  ///
  /// In en, this message translates to:
  /// **'Items'**
  String get items;

  /// No description provided for @newTxt.
  ///
  /// In en, this message translates to:
  /// **'New'**
  String get newTxt;

  /// No description provided for @businessOverview.
  ///
  /// In en, this message translates to:
  /// **'Business overview'**
  String get businessOverview;

  /// No description provided for @totalProducts.
  ///
  /// In en, this message translates to:
  /// **'Total Products'**
  String get totalProducts;

  /// No description provided for @receivable.
  ///
  /// In en, this message translates to:
  /// **'Receivable'**
  String get receivable;

  /// No description provided for @payable.
  ///
  /// In en, this message translates to:
  /// **'Payable'**
  String get payable;

  /// No description provided for @stockValue.
  ///
  /// In en, this message translates to:
  /// **'Stock Value'**
  String get stockValue;

  /// No description provided for @todaySales.
  ///
  /// In en, this message translates to:
  /// **'Today Sales'**
  String get todaySales;

  /// No description provided for @todayPurchases.
  ///
  /// In en, this message translates to:
  /// **'Today Purchases'**
  String get todayPurchases;

  /// No description provided for @quickActions.
  ///
  /// In en, this message translates to:
  /// **'Quick Actions'**
  String get quickActions;

  /// No description provided for @sales.
  ///
  /// In en, this message translates to:
  /// **'Sales'**
  String get sales;

  /// No description provided for @purchases.
  ///
  /// In en, this message translates to:
  /// **'Purchases'**
  String get purchases;

  /// No description provided for @searchParty.
  ///
  /// In en, this message translates to:
  /// **'Search Party or Bill #...'**
  String get searchParty;

  /// No description provided for @recentSales.
  ///
  /// In en, this message translates to:
  /// **'Recent Sales'**
  String get recentSales;

  /// No description provided for @recentPurchases.
  ///
  /// In en, this message translates to:
  /// **'Recent Purchases'**
  String get recentPurchases;

  /// No description provided for @noRecords.
  ///
  /// In en, this message translates to:
  /// **'No records'**
  String get noRecords;

  /// No description provided for @customer.
  ///
  /// In en, this message translates to:
  /// **'Customer'**
  String get customer;

  /// No description provided for @supplier.
  ///
  /// In en, this message translates to:
  /// **'Supplier'**
  String get supplier;

  /// No description provided for @billNo.
  ///
  /// In en, this message translates to:
  /// **'Bill No'**
  String get billNo;

  /// No description provided for @batchNo.
  ///
  /// In en, this message translates to:
  /// **'Batch No'**
  String get batchNo;

  /// No description provided for @total.
  ///
  /// In en, this message translates to:
  /// **'Total'**
  String get total;

  /// No description provided for @date.
  ///
  /// In en, this message translates to:
  /// **'Date'**
  String get date;

  /// No description provided for @netProfit.
  ///
  /// In en, this message translates to:
  /// **'Net Profit'**
  String get netProfit;

  /// No description provided for @netLoss.
  ///
  /// In en, this message translates to:
  /// **'Net Loss'**
  String get netLoss;

  /// No description provided for @profitAndLoss.
  ///
  /// In en, this message translates to:
  /// **'Profit & Loss'**
  String get profitAndLoss;

  /// No description provided for @cashInHand.
  ///
  /// In en, this message translates to:
  /// **'Cash In Hand'**
  String get cashInHand;

  /// No description provided for @grossProfit.
  ///
  /// In en, this message translates to:
  /// **'Gross Profit'**
  String get grossProfit;

  /// No description provided for @allTime.
  ///
  /// In en, this message translates to:
  /// **'All Time'**
  String get allTime;

  /// No description provided for @today.
  ///
  /// In en, this message translates to:
  /// **'Today'**
  String get today;

  /// No description provided for @thisWeek.
  ///
  /// In en, this message translates to:
  /// **'This Week'**
  String get thisWeek;

  /// No description provided for @thisMonth.
  ///
  /// In en, this message translates to:
  /// **'This Month'**
  String get thisMonth;

  /// No description provided for @custom.
  ///
  /// In en, this message translates to:
  /// **'Custom'**
  String get custom;

  /// No description provided for @party.
  ///
  /// In en, this message translates to:
  /// **'Party'**
  String get party;

  /// No description provided for @editProduct.
  ///
  /// In en, this message translates to:
  /// **'Edit Product'**
  String get editProduct;

  /// No description provided for @productName.
  ///
  /// In en, this message translates to:
  /// **'Product Name'**
  String get productName;

  /// No description provided for @unit.
  ///
  /// In en, this message translates to:
  /// **'Unit'**
  String get unit;

  /// No description provided for @salePrice.
  ///
  /// In en, this message translates to:
  /// **'Sale Price'**
  String get salePrice;

  /// No description provided for @buyPrice.
  ///
  /// In en, this message translates to:
  /// **'Buy Price'**
  String get buyPrice;

  /// No description provided for @cancel.
  ///
  /// In en, this message translates to:
  /// **'Cancel'**
  String get cancel;

  /// No description provided for @save.
  ///
  /// In en, this message translates to:
  /// **'Save'**
  String get save;

  /// No description provided for @addProduct.
  ///
  /// In en, this message translates to:
  /// **'Add Product'**
  String get addProduct;

  /// No description provided for @productDesc.
  ///
  /// In en, this message translates to:
  /// **'Master product list & stock overview'**
  String get productDesc;

  /// No description provided for @searchProduct.
  ///
  /// In en, this message translates to:
  /// **'Search product...'**
  String get searchProduct;

  /// No description provided for @stockFilter.
  ///
  /// In en, this message translates to:
  /// **'Stock Filter'**
  String get stockFilter;

  /// No description provided for @all.
  ///
  /// In en, this message translates to:
  /// **'All'**
  String get all;

  /// No description provided for @inStock.
  ///
  /// In en, this message translates to:
  /// **'In Stock'**
  String get inStock;

  /// No description provided for @lowStock.
  ///
  /// In en, this message translates to:
  /// **'Low Stock'**
  String get lowStock;

  /// No description provided for @outOfStock.
  ///
  /// In en, this message translates to:
  /// **'Out of Stock'**
  String get outOfStock;

  /// No description provided for @noProducts.
  ///
  /// In en, this message translates to:
  /// **'No products found'**
  String get noProducts;

  /// No description provided for @productUpper.
  ///
  /// In en, this message translates to:
  /// **'PRODUCT'**
  String get productUpper;

  /// No description provided for @unitUpper.
  ///
  /// In en, this message translates to:
  /// **'UNIT'**
  String get unitUpper;

  /// No description provided for @unitPriceUpper.
  ///
  /// In en, this message translates to:
  /// **'UNIT PRICE'**
  String get unitPriceUpper;

  /// No description provided for @stockUpper.
  ///
  /// In en, this message translates to:
  /// **'STOCK'**
  String get stockUpper;

  /// No description provided for @statusUpper.
  ///
  /// In en, this message translates to:
  /// **'STATUS'**
  String get statusUpper;

  /// No description provided for @actionUpper.
  ///
  /// In en, this message translates to:
  /// **'ACTION'**
  String get actionUpper;

  /// No description provided for @required.
  ///
  /// In en, this message translates to:
  /// **'Required'**
  String get required;

  /// No description provided for @enterValidPrice.
  ///
  /// In en, this message translates to:
  /// **'Enter valid price'**
  String get enterValidPrice;

  /// No description provided for @setSecretPassFirst.
  ///
  /// In en, this message translates to:
  /// **'Please set a secret password in Business Settings first.'**
  String get setSecretPassFirst;

  /// No description provided for @enterSecretPass.
  ///
  /// In en, this message translates to:
  /// **'Enter Secret Password'**
  String get enterSecretPass;

  /// No description provided for @password.
  ///
  /// In en, this message translates to:
  /// **'Password'**
  String get password;

  /// No description provided for @verify.
  ///
  /// In en, this message translates to:
  /// **'Verify'**
  String get verify;

  /// No description provided for @incorrectPass.
  ///
  /// In en, this message translates to:
  /// **'Incorrect password!'**
  String get incorrectPass;

  /// No description provided for @productDetails.
  ///
  /// In en, this message translates to:
  /// **'Product Details'**
  String get productDetails;

  /// No description provided for @currentStock.
  ///
  /// In en, this message translates to:
  /// **'Current Stock'**
  String get currentStock;

  /// No description provided for @reservedQty.
  ///
  /// In en, this message translates to:
  /// **'Reserved Qty'**
  String get reservedQty;

  /// No description provided for @customDetails.
  ///
  /// In en, this message translates to:
  /// **'Custom Details'**
  String get customDetails;

  /// No description provided for @close.
  ///
  /// In en, this message translates to:
  /// **'Close'**
  String get close;

  /// No description provided for @partiesTitle.
  ///
  /// In en, this message translates to:
  /// **'Parties (Khata)'**
  String get partiesTitle;

  /// No description provided for @khataAccounts.
  ///
  /// In en, this message translates to:
  /// **'Khata (Accounts)'**
  String get khataAccounts;

  /// No description provided for @customers.
  ///
  /// In en, this message translates to:
  /// **'Customers'**
  String get customers;

  /// No description provided for @suppliers.
  ///
  /// In en, this message translates to:
  /// **'Suppliers'**
  String get suppliers;

  /// No description provided for @searchCustomer.
  ///
  /// In en, this message translates to:
  /// **'Search Customer'**
  String get searchCustomer;

  /// No description provided for @searchSupplier.
  ///
  /// In en, this message translates to:
  /// **'Search Supplier'**
  String get searchSupplier;

  /// No description provided for @noCustomers.
  ///
  /// In en, this message translates to:
  /// **'No customers found'**
  String get noCustomers;

  /// No description provided for @noSuppliers.
  ///
  /// In en, this message translates to:
  /// **'No suppliers found'**
  String get noSuppliers;

  /// No description provided for @settled.
  ///
  /// In en, this message translates to:
  /// **'Settled'**
  String get settled;

  /// No description provided for @toReceive.
  ///
  /// In en, this message translates to:
  /// **'To Receive'**
  String get toReceive;

  /// No description provided for @toPay.
  ///
  /// In en, this message translates to:
  /// **'To Pay'**
  String get toPay;

  /// No description provided for @paid.
  ///
  /// In en, this message translates to:
  /// **'Paid'**
  String get paid;

  /// No description provided for @pending.
  ///
  /// In en, this message translates to:
  /// **'Pending'**
  String get pending;

  /// No description provided for @ledger.
  ///
  /// In en, this message translates to:
  /// **'Ledger'**
  String get ledger;

  /// No description provided for @receive.
  ///
  /// In en, this message translates to:
  /// **'Receive'**
  String get receive;

  /// No description provided for @pay.
  ///
  /// In en, this message translates to:
  /// **'Pay'**
  String get pay;

  /// No description provided for @nameUpper.
  ///
  /// In en, this message translates to:
  /// **'NAME'**
  String get nameUpper;

  /// No description provided for @totalUpper.
  ///
  /// In en, this message translates to:
  /// **'TOTAL'**
  String get totalUpper;

  /// No description provided for @paidReceivedUpper.
  ///
  /// In en, this message translates to:
  /// **'PAID / RECEIVED'**
  String get paidReceivedUpper;

  /// No description provided for @pendingUpper.
  ///
  /// In en, this message translates to:
  /// **'PENDING'**
  String get pendingUpper;

  /// No description provided for @receiveAmount.
  ///
  /// In en, this message translates to:
  /// **'Receive Amount'**
  String get receiveAmount;

  /// No description provided for @payAmount.
  ///
  /// In en, this message translates to:
  /// **'Pay Amount'**
  String get payAmount;

  /// No description provided for @againstBillOptional.
  ///
  /// In en, this message translates to:
  /// **'Against Bill (Optional)'**
  String get againstBillOptional;

  /// No description provided for @lumpSumNoBill.
  ///
  /// In en, this message translates to:
  /// **'Lump Sum (No Bill)'**
  String get lumpSumNoBill;

  /// No description provided for @billNumber.
  ///
  /// In en, this message translates to:
  /// **'Bill #'**
  String get billNumber;

  /// No description provided for @billPending.
  ///
  /// In en, this message translates to:
  /// **'Bill Pending'**
  String get billPending;

  /// No description provided for @amount.
  ///
  /// In en, this message translates to:
  /// **'Amount'**
  String get amount;

  /// No description provided for @cash.
  ///
  /// In en, this message translates to:
  /// **'Cash'**
  String get cash;

  /// No description provided for @bank.
  ///
  /// In en, this message translates to:
  /// **'Bank'**
  String get bank;

  /// No description provided for @bankName.
  ///
  /// In en, this message translates to:
  /// **'Bank Name'**
  String get bankName;

  /// No description provided for @accountNo.
  ///
  /// In en, this message translates to:
  /// **'Account No'**
  String get accountNo;

  /// No description provided for @reference.
  ///
  /// In en, this message translates to:
  /// **'Reference'**
  String get reference;

  /// No description provided for @amountMustBeGreaterThanZero.
  ///
  /// In en, this message translates to:
  /// **'Amount must be greater than zero'**
  String get amountMustBeGreaterThanZero;

  /// No description provided for @amountCannotExceedBillPending.
  ///
  /// In en, this message translates to:
  /// **'Amount cannot exceed bill pending'**
  String get amountCannotExceedBillPending;

  /// No description provided for @amountCannotExceedTotalPending.
  ///
  /// In en, this message translates to:
  /// **'Amount cannot exceed total pending'**
  String get amountCannotExceedTotalPending;

  /// No description provided for @bankNameRequired.
  ///
  /// In en, this message translates to:
  /// **'Bank name is required'**
  String get bankNameRequired;

  /// No description provided for @deleteAllCashTitle.
  ///
  /// In en, this message translates to:
  /// **'Delete ALL Cash Entries'**
  String get deleteAllCashTitle;

  /// No description provided for @deleteAllCashMsg.
  ///
  /// In en, this message translates to:
  /// **'This will permanently delete ALL cash entries.\n\nThis action CANNOT be undone.\n\nAre you sure?'**
  String get deleteAllCashMsg;

  /// No description provided for @deleteCashTitle.
  ///
  /// In en, this message translates to:
  /// **'Delete Cash Entry'**
  String get deleteCashTitle;

  /// No description provided for @deleteCashMsg.
  ///
  /// In en, this message translates to:
  /// **'This will delete this entry.\nThis action cannot be undone.'**
  String get deleteCashMsg;

  /// No description provided for @editCustomer.
  ///
  /// In en, this message translates to:
  /// **'Edit Customer'**
  String get editCustomer;

  /// No description provided for @editSupplier.
  ///
  /// In en, this message translates to:
  /// **'Edit Supplier'**
  String get editSupplier;

  /// No description provided for @name.
  ///
  /// In en, this message translates to:
  /// **'Name'**
  String get name;

  /// No description provided for @phoneOptional.
  ///
  /// In en, this message translates to:
  /// **'Phone (optional)'**
  String get phoneOptional;

  /// No description provided for @phoneHint.
  ///
  /// In en, this message translates to:
  /// **'e.g. 03000000000'**
  String get phoneHint;

  /// No description provided for @addressOptional.
  ///
  /// In en, this message translates to:
  /// **'Address (optional)'**
  String get addressOptional;

  /// No description provided for @validPhone.
  ///
  /// In en, this message translates to:
  /// **'Enter a valid phone number'**
  String get validPhone;

  /// No description provided for @nameRequired.
  ///
  /// In en, this message translates to:
  /// **'Name is required'**
  String get nameRequired;

  /// No description provided for @totalSales.
  ///
  /// In en, this message translates to:
  /// **'Total Sales'**
  String get totalSales;

  /// No description provided for @totalPurchases.
  ///
  /// In en, this message translates to:
  /// **'Total Purchases'**
  String get totalPurchases;

  /// No description provided for @received.
  ///
  /// In en, this message translates to:
  /// **'Received'**
  String get received;

  /// No description provided for @balance.
  ///
  /// In en, this message translates to:
  /// **'Balance'**
  String get balance;

  /// No description provided for @noCashEntries.
  ///
  /// In en, this message translates to:
  /// **'No cash entries'**
  String get noCashEntries;

  /// No description provided for @bill.
  ///
  /// In en, this message translates to:
  /// **'Bill'**
  String get bill;

  /// No description provided for @deleteAllCashEntries.
  ///
  /// In en, this message translates to:
  /// **'Delete All Cash Entries'**
  String get deleteAllCashEntries;

  /// No description provided for @mode.
  ///
  /// In en, this message translates to:
  /// **'MODE'**
  String get mode;

  /// No description provided for @detail.
  ///
  /// In en, this message translates to:
  /// **'DETAIL'**
  String get detail;

  /// No description provided for @noProductData.
  ///
  /// In en, this message translates to:
  /// **'No product data'**
  String get noProductData;

  /// No description provided for @totalPurchased.
  ///
  /// In en, this message translates to:
  /// **'Total Purchased'**
  String get totalPurchased;

  /// No description provided for @totalSold.
  ///
  /// In en, this message translates to:
  /// **'Total Sold'**
  String get totalSold;

  /// No description provided for @stockInHand.
  ///
  /// In en, this message translates to:
  /// **'Stock In Hand'**
  String get stockInHand;

  /// No description provided for @totalBusiness.
  ///
  /// In en, this message translates to:
  /// **'Total Business'**
  String get totalBusiness;

  /// No description provided for @cashTotal.
  ///
  /// In en, this message translates to:
  /// **'Cash Total'**
  String get cashTotal;

  /// No description provided for @totalCustomers.
  ///
  /// In en, this message translates to:
  /// **'Total Customers'**
  String get totalCustomers;

  /// No description provided for @totalSuppliers.
  ///
  /// In en, this message translates to:
  /// **'Total Suppliers'**
  String get totalSuppliers;

  /// No description provided for @cashEntries.
  ///
  /// In en, this message translates to:
  /// **'Cash Entries'**
  String get cashEntries;

  /// No description provided for @productEntries.
  ///
  /// In en, this message translates to:
  /// **'Product Entries'**
  String get productEntries;

  /// No description provided for @stockSummary.
  ///
  /// In en, this message translates to:
  /// **'Stock Summary'**
  String get stockSummary;

  /// No description provided for @printLedger.
  ///
  /// In en, this message translates to:
  /// **'Print Ledger'**
  String get printLedger;

  /// No description provided for @transactionDeleted.
  ///
  /// In en, this message translates to:
  /// **'Transaction deleted successfully'**
  String get transactionDeleted;

  /// No description provided for @newSale.
  ///
  /// In en, this message translates to:
  /// **'New Sale'**
  String get newSale;

  /// No description provided for @newPurchase.
  ///
  /// In en, this message translates to:
  /// **'New Purchase'**
  String get newPurchase;

  /// No description provided for @sale.
  ///
  /// In en, this message translates to:
  /// **'Sale'**
  String get sale;

  /// No description provided for @purchase.
  ///
  /// In en, this message translates to:
  /// **'Purchase'**
  String get purchase;

  /// No description provided for @transactionDate.
  ///
  /// In en, this message translates to:
  /// **'Transaction Date'**
  String get transactionDate;

  /// No description provided for @reserveProduct.
  ///
  /// In en, this message translates to:
  /// **'Reserve product (deliver later)'**
  String get reserveProduct;

  /// No description provided for @reserveProductDesc.
  ///
  /// In en, this message translates to:
  /// **'Products will be recorded as reserved. Stock won\'t be locked or deducted until you release it later.'**
  String get reserveProductDesc;

  /// No description provided for @batchNumber.
  ///
  /// In en, this message translates to:
  /// **'Batch Number'**
  String get batchNumber;

  /// No description provided for @productsTotal.
  ///
  /// In en, this message translates to:
  /// **'Products Total'**
  String get productsTotal;

  /// No description provided for @charges.
  ///
  /// In en, this message translates to:
  /// **'Charges'**
  String get charges;

  /// No description provided for @grandTotal.
  ///
  /// In en, this message translates to:
  /// **'Grand Total'**
  String get grandTotal;

  /// No description provided for @remaining.
  ///
  /// In en, this message translates to:
  /// **'Remaining'**
  String get remaining;

  /// No description provided for @saveTransaction.
  ///
  /// In en, this message translates to:
  /// **'Save Transaction'**
  String get saveTransaction;

  /// No description provided for @selectCustomerOrSupplier.
  ///
  /// In en, this message translates to:
  /// **'Select customer or supplier'**
  String get selectCustomerOrSupplier;

  /// No description provided for @billNumberRequired.
  ///
  /// In en, this message translates to:
  /// **'Bill number is required'**
  String get billNumberRequired;

  /// No description provided for @batchNumberRequired.
  ///
  /// In en, this message translates to:
  /// **'Batch number is required'**
  String get batchNumberRequired;

  /// No description provided for @addAtLeastOneProduct.
  ///
  /// In en, this message translates to:
  /// **'Add at least one product'**
  String get addAtLeastOneProduct;

  /// No description provided for @invalidProductQtyOrPrice.
  ///
  /// In en, this message translates to:
  /// **'Invalid product, quantity, or price'**
  String get invalidProductQtyOrPrice;

  /// No description provided for @selectBatchForAllProducts.
  ///
  /// In en, this message translates to:
  /// **'Select batch for all products'**
  String get selectBatchForAllProducts;

  /// No description provided for @saleReservedSuccessfully.
  ///
  /// In en, this message translates to:
  /// **'Sale reserved successfully'**
  String get saleReservedSuccessfully;

  /// No description provided for @transactionSavedSuccessfully.
  ///
  /// In en, this message translates to:
  /// **'Transaction saved successfully'**
  String get transactionSavedSuccessfully;

  /// No description provided for @paymentMethod.
  ///
  /// In en, this message translates to:
  /// **'Payment Method'**
  String get paymentMethod;

  /// No description provided for @transportCharges.
  ///
  /// In en, this message translates to:
  /// **'Transport Charges'**
  String get transportCharges;

  /// No description provided for @labourCharges.
  ///
  /// In en, this message translates to:
  /// **'Labour Charges'**
  String get labourCharges;

  /// No description provided for @selectProduct.
  ///
  /// In en, this message translates to:
  /// **'Select Product'**
  String get selectProduct;

  /// No description provided for @selectBatch.
  ///
  /// In en, this message translates to:
  /// **'Select Batch'**
  String get selectBatch;

  /// No description provided for @qty.
  ///
  /// In en, this message translates to:
  /// **'Qty'**
  String get qty;

  /// No description provided for @price.
  ///
  /// In en, this message translates to:
  /// **'Price'**
  String get price;

  /// No description provided for @paidAmount.
  ///
  /// In en, this message translates to:
  /// **'Paid Amount'**
  String get paidAmount;

  /// No description provided for @addCustomer.
  ///
  /// In en, this message translates to:
  /// **'Add Customer'**
  String get addCustomer;

  /// No description provided for @addSupplier.
  ///
  /// In en, this message translates to:
  /// **'Add Supplier'**
  String get addSupplier;

  /// No description provided for @enterCustomerSupplierName.
  ///
  /// In en, this message translates to:
  /// **'Enter customer / supplier name'**
  String get enterCustomerSupplierName;

  /// No description provided for @enterBusinessShippingAddress.
  ///
  /// In en, this message translates to:
  /// **'Enter business or shipping address'**
  String get enterBusinessShippingAddress;

  /// No description provided for @alreadyExists.
  ///
  /// In en, this message translates to:
  /// **'already exists'**
  String get alreadyExists;

  /// No description provided for @editTransaction.
  ///
  /// In en, this message translates to:
  /// **'Edit Transaction'**
  String get editTransaction;

  /// No description provided for @transactionUpdatedSuccessfully.
  ///
  /// In en, this message translates to:
  /// **'Transaction updated successfully'**
  String get transactionUpdatedSuccessfully;

  /// No description provided for @salePurchase.
  ///
  /// In en, this message translates to:
  /// **'Sale / Purchase'**
  String get salePurchase;

  /// No description provided for @partyDetails.
  ///
  /// In en, this message translates to:
  /// **'Party Details'**
  String get partyDetails;

  /// No description provided for @invoiceItems.
  ///
  /// In en, this message translates to:
  /// **'Invoice Items'**
  String get invoiceItems;

  /// No description provided for @addNewProduct.
  ///
  /// In en, this message translates to:
  /// **'Add New Product'**
  String get addNewProduct;

  /// No description provided for @updateTransaction.
  ///
  /// In en, this message translates to:
  /// **'Update Transaction'**
  String get updateTransaction;

  /// No description provided for @overview.
  ///
  /// In en, this message translates to:
  /// **'Overview'**
  String get overview;

  /// No description provided for @totalExpense.
  ///
  /// In en, this message translates to:
  /// **'Total Expense'**
  String get totalExpense;

  /// No description provided for @noExpensesForThisPeriod.
  ///
  /// In en, this message translates to:
  /// **'No expenses for this period'**
  String get noExpensesForThisPeriod;

  /// No description provided for @dateCaps.
  ///
  /// In en, this message translates to:
  /// **'DATE'**
  String get dateCaps;

  /// No description provided for @titleCaps.
  ///
  /// In en, this message translates to:
  /// **'TITLE'**
  String get titleCaps;

  /// No description provided for @categoryCaps.
  ///
  /// In en, this message translates to:
  /// **'CATEGORY'**
  String get categoryCaps;

  /// No description provided for @noteCaps.
  ///
  /// In en, this message translates to:
  /// **'NOTE'**
  String get noteCaps;

  /// No description provided for @amountCaps.
  ///
  /// In en, this message translates to:
  /// **'AMOUNT'**
  String get amountCaps;

  /// No description provided for @addExpense.
  ///
  /// In en, this message translates to:
  /// **'Add Expense'**
  String get addExpense;

  /// No description provided for @title.
  ///
  /// In en, this message translates to:
  /// **'Title'**
  String get title;

  /// No description provided for @requiredField.
  ///
  /// In en, this message translates to:
  /// **'Required'**
  String get requiredField;

  /// No description provided for @enterValidAmount.
  ///
  /// In en, this message translates to:
  /// **'Enter valid amount'**
  String get enterValidAmount;

  /// No description provided for @category.
  ///
  /// In en, this message translates to:
  /// **'Category'**
  String get category;

  /// No description provided for @general.
  ///
  /// In en, this message translates to:
  /// **'General'**
  String get general;

  /// No description provided for @fuel.
  ///
  /// In en, this message translates to:
  /// **'Fuel'**
  String get fuel;

  /// No description provided for @salary.
  ///
  /// In en, this message translates to:
  /// **'Salary'**
  String get salary;

  /// No description provided for @utilities.
  ///
  /// In en, this message translates to:
  /// **'Utilities'**
  String get utilities;

  /// No description provided for @office.
  ///
  /// In en, this message translates to:
  /// **'Office'**
  String get office;

  /// No description provided for @noteOptional.
  ///
  /// In en, this message translates to:
  /// **'Note (optional)'**
  String get noteOptional;

  /// No description provided for @customQuotation.
  ///
  /// In en, this message translates to:
  /// **'Custom Quotation'**
  String get customQuotation;

  /// No description provided for @whatsapp.
  ///
  /// In en, this message translates to:
  /// **'WhatsApp'**
  String get whatsapp;

  /// No description provided for @generatePdf.
  ///
  /// In en, this message translates to:
  /// **'Generate PDF'**
  String get generatePdf;

  /// No description provided for @customerNameOptional.
  ///
  /// In en, this message translates to:
  /// **'Customer Name (Optional)'**
  String get customerNameOptional;

  /// No description provided for @customerWhatsappOptional.
  ///
  /// In en, this message translates to:
  /// **'Customer WhatsApp No. (Optional)'**
  String get customerWhatsappOptional;

  /// No description provided for @egPhone.
  ///
  /// In en, this message translates to:
  /// **'e.g. +923001234567'**
  String get egPhone;

  /// No description provided for @itemName.
  ///
  /// In en, this message translates to:
  /// **'Item Name'**
  String get itemName;

  /// No description provided for @unitPrice.
  ///
  /// In en, this message translates to:
  /// **'Unit Price'**
  String get unitPrice;

  /// No description provided for @amountPrefix.
  ///
  /// In en, this message translates to:
  /// **'Amount: Rs '**
  String get amountPrefix;

  /// No description provided for @totalPrefix.
  ///
  /// In en, this message translates to:
  /// **'Total: Rs '**
  String get totalPrefix;

  /// No description provided for @addItem.
  ///
  /// In en, this message translates to:
  /// **'Add Item'**
  String get addItem;

  /// No description provided for @pickProduct.
  ///
  /// In en, this message translates to:
  /// **'Pick Product'**
  String get pickProduct;

  /// No description provided for @search.
  ///
  /// In en, this message translates to:
  /// **'Search...'**
  String get search;

  /// No description provided for @clearBtn.
  ///
  /// In en, this message translates to:
  /// **'Clear'**
  String get clearBtn;

  /// No description provided for @inWord.
  ///
  /// In en, this message translates to:
  /// **'In'**
  String get inWord;

  /// No description provided for @outWord.
  ///
  /// In en, this message translates to:
  /// **'Out'**
  String get outWord;

  /// No description provided for @cashIn.
  ///
  /// In en, this message translates to:
  /// **'Cash In'**
  String get cashIn;

  /// No description provided for @cashOut.
  ///
  /// In en, this message translates to:
  /// **'Cash Out'**
  String get cashOut;

  /// No description provided for @cashWord.
  ///
  /// In en, this message translates to:
  /// **'Cash'**
  String get cashWord;

  /// No description provided for @batchAudit.
  ///
  /// In en, this message translates to:
  /// **'Batch Audit'**
  String get batchAudit;

  /// No description provided for @batchNotFoundOrInvalidArguments.
  ///
  /// In en, this message translates to:
  /// **'Batch not found or invalid arguments'**
  String get batchNotFoundOrInvalidArguments;

  /// No description provided for @noSalesRecordedFromThisBatchYet.
  ///
  /// In en, this message translates to:
  /// **'No sales recorded from this batch yet.'**
  String get noSalesRecordedFromThisBatchYet;

  /// No description provided for @salesHistory.
  ///
  /// In en, this message translates to:
  /// **'Sales History'**
  String get salesHistory;

  /// No description provided for @totalQtySold.
  ///
  /// In en, this message translates to:
  /// **'Total Qty Sold:'**
  String get totalQtySold;

  /// No description provided for @totalRevenue.
  ///
  /// In en, this message translates to:
  /// **'Total Revenue:'**
  String get totalRevenue;

  /// No description provided for @totalProfitLoss.
  ///
  /// In en, this message translates to:
  /// **'Total Profit/Loss:'**
  String get totalProfitLoss;

  /// No description provided for @stockValueAlt.
  ///
  /// In en, this message translates to:
  /// **'Stock Value:'**
  String get stockValueAlt;

  /// No description provided for @auditRemaining.
  ///
  /// In en, this message translates to:
  /// **'Audit Remaining:'**
  String get auditRemaining;

  /// No description provided for @warningDatabaseRemainingDiffersFromAuditCalculation.
  ///
  /// In en, this message translates to:
  /// **'WARNING: Database remaining differs from audit calculation!'**
  String get warningDatabaseRemainingDiffersFromAuditCalculation;

  /// No description provided for @cashFlow.
  ///
  /// In en, this message translates to:
  /// **'Cash Flow'**
  String get cashFlow;

  /// No description provided for @partyOutstanding.
  ///
  /// In en, this message translates to:
  /// **'Party Outstanding'**
  String get partyOutstanding;

  /// No description provided for @period.
  ///
  /// In en, this message translates to:
  /// **'Period'**
  String get period;

  /// No description provided for @noOutstandingParties.
  ///
  /// In en, this message translates to:
  /// **'No outstanding parties'**
  String get noOutstandingParties;

  /// No description provided for @partyAlt.
  ///
  /// In en, this message translates to:
  /// **'PARTY'**
  String get partyAlt;

  /// No description provided for @type.
  ///
  /// In en, this message translates to:
  /// **'TYPE'**
  String get type;

  /// No description provided for @cashAlt.
  ///
  /// In en, this message translates to:
  /// **'CASH'**
  String get cashAlt;

  /// No description provided for @outstanding.
  ///
  /// In en, this message translates to:
  /// **'OUTSTANDING'**
  String get outstanding;

  /// No description provided for @selectAPartyToViewStatement.
  ///
  /// In en, this message translates to:
  /// **'Select a party to view statement'**
  String get selectAPartyToViewStatement;

  /// No description provided for @totalAmount.
  ///
  /// In en, this message translates to:
  /// **'Total Amount'**
  String get totalAmount;

  /// No description provided for @noInvoicesFound.
  ///
  /// In en, this message translates to:
  /// **'No invoices found'**
  String get noInvoicesFound;

  /// No description provided for @product.
  ///
  /// In en, this message translates to:
  /// **'Product'**
  String get product;

  /// No description provided for @invoicePdf.
  ///
  /// In en, this message translates to:
  /// **'Invoice PDF'**
  String get invoicePdf;

  /// No description provided for @noPaymentsFound.
  ///
  /// In en, this message translates to:
  /// **'No payments found'**
  String get noPaymentsFound;

  /// No description provided for @partyStatement.
  ///
  /// In en, this message translates to:
  /// **'Party Statement'**
  String get partyStatement;

  /// No description provided for @invoices.
  ///
  /// In en, this message translates to:
  /// **'Invoices'**
  String get invoices;

  /// No description provided for @payments.
  ///
  /// In en, this message translates to:
  /// **'Payments'**
  String get payments;

  /// No description provided for @downloadPdf.
  ///
  /// In en, this message translates to:
  /// **'Download PDF'**
  String get downloadPdf;

  /// No description provided for @share.
  ///
  /// In en, this message translates to:
  /// **'Share'**
  String get share;

  /// No description provided for @noStockAvailable.
  ///
  /// In en, this message translates to:
  /// **'No stock available'**
  String get noStockAvailable;

  /// No description provided for @variant.
  ///
  /// In en, this message translates to:
  /// **'Variant'**
  String get variant;

  /// No description provided for @stock.
  ///
  /// In en, this message translates to:
  /// **'Stock'**
  String get stock;

  /// No description provided for @salesVsPurchases.
  ///
  /// In en, this message translates to:
  /// **'Sales vs Purchases'**
  String get salesVsPurchases;

  /// No description provided for @businessGrowthOverview.
  ///
  /// In en, this message translates to:
  /// **'Business growth overview'**
  String get businessGrowthOverview;

  /// No description provided for @cashMovementSummary.
  ///
  /// In en, this message translates to:
  /// **'Cash movement summary'**
  String get cashMovementSummary;

  /// No description provided for @trialBalance.
  ///
  /// In en, this message translates to:
  /// **'Trial Balance'**
  String get trialBalance;

  /// No description provided for @debitCreditVerification.
  ///
  /// In en, this message translates to:
  /// **'Debit & credit verification'**
  String get debitCreditVerification;

  /// No description provided for @partyLedger.
  ///
  /// In en, this message translates to:
  /// **'Party Ledger'**
  String get partyLedger;

  /// No description provided for @customerSupplierFullHistory.
  ///
  /// In en, this message translates to:
  /// **'Customer & Supplier full history'**
  String get customerSupplierFullHistory;

  /// No description provided for @customerSupplierBalances.
  ///
  /// In en, this message translates to:
  /// **'Customer & supplier balances'**
  String get customerSupplierBalances;

  /// No description provided for @selectPeriod.
  ///
  /// In en, this message translates to:
  /// **'Select Period'**
  String get selectPeriod;

  /// No description provided for @grossDebit.
  ///
  /// In en, this message translates to:
  /// **'Gross Debit'**
  String get grossDebit;

  /// No description provided for @grossCredit.
  ///
  /// In en, this message translates to:
  /// **'Gross Credit'**
  String get grossCredit;

  /// No description provided for @netDebit.
  ///
  /// In en, this message translates to:
  /// **'Net Debit'**
  String get netDebit;

  /// No description provided for @netCredit.
  ///
  /// In en, this message translates to:
  /// **'Net Credit'**
  String get netCredit;

  /// No description provided for @settingsSaved.
  ///
  /// In en, this message translates to:
  /// **'Settings saved'**
  String get settingsSaved;

  /// No description provided for @addCustomField.
  ///
  /// In en, this message translates to:
  /// **'Add Custom Field'**
  String get addCustomField;

  /// No description provided for @text.
  ///
  /// In en, this message translates to:
  /// **'Text'**
  String get text;

  /// No description provided for @number.
  ///
  /// In en, this message translates to:
  /// **'Number'**
  String get number;

  /// No description provided for @requiredAlt.
  ///
  /// In en, this message translates to:
  /// **'Required?'**
  String get requiredAlt;

  /// No description provided for @add.
  ///
  /// In en, this message translates to:
  /// **'Add'**
  String get add;

  /// No description provided for @businessSettings.
  ///
  /// In en, this message translates to:
  /// **'Business Settings'**
  String get businessSettings;

  /// No description provided for @businessDetails.
  ///
  /// In en, this message translates to:
  /// **'Business Details'**
  String get businessDetails;

  /// No description provided for @securitySettings.
  ///
  /// In en, this message translates to:
  /// **'Security Settings'**
  String get securitySettings;

  /// No description provided for @invoiceSettings.
  ///
  /// In en, this message translates to:
  /// **'Invoice Settings'**
  String get invoiceSettings;

  /// No description provided for @standardClassic.
  ///
  /// In en, this message translates to:
  /// **'Standard (Classic)'**
  String get standardClassic;

  /// No description provided for @modernColoredStylish.
  ///
  /// In en, this message translates to:
  /// **'Modern (Colored & Stylish)'**
  String get modernColoredStylish;

  /// No description provided for @minimalCleanSimple.
  ///
  /// In en, this message translates to:
  /// **'Minimal (Clean & Simple)'**
  String get minimalCleanSimple;

  /// No description provided for @thermal80mmPos.
  ///
  /// In en, this message translates to:
  /// **'Thermal 80mm (POS)'**
  String get thermal80mmPos;

  /// No description provided for @najidUrduCustomRtl.
  ///
  /// In en, this message translates to:
  /// **'Najid Urdu (Custom RTL)'**
  String get najidUrduCustomRtl;

  /// No description provided for @previewStandardTemplate.
  ///
  /// In en, this message translates to:
  /// **'Preview Standard Template'**
  String get previewStandardTemplate;

  /// No description provided for @previewModernTemplate.
  ///
  /// In en, this message translates to:
  /// **'Preview Modern Template'**
  String get previewModernTemplate;

  /// No description provided for @previewMinimalTemplate.
  ///
  /// In en, this message translates to:
  /// **'Preview Minimal Template'**
  String get previewMinimalTemplate;

  /// No description provided for @previewNajidUrduTemplate.
  ///
  /// In en, this message translates to:
  /// **'Preview Najid Urdu Template'**
  String get previewNajidUrduTemplate;

  /// No description provided for @previewThermal80mmTemplate.
  ///
  /// In en, this message translates to:
  /// **'Preview Thermal 80mm Template'**
  String get previewThermal80mmTemplate;

  /// No description provided for @regionalTax.
  ///
  /// In en, this message translates to:
  /// **'Regional & Tax'**
  String get regionalTax;

  /// No description provided for @enableGlobalTax.
  ///
  /// In en, this message translates to:
  /// **'Enable Global Tax?'**
  String get enableGlobalTax;

  /// No description provided for @productSettings.
  ///
  /// In en, this message translates to:
  /// **'Product Settings'**
  String get productSettings;

  /// No description provided for @showCustomFieldsInAppLists.
  ///
  /// In en, this message translates to:
  /// **'Show Custom Fields in App Lists?'**
  String get showCustomFieldsInAppLists;

  /// No description provided for @ifDisabledCustomDetailsWillOnlyBeVisibleWhenYouViewOrEditAProduct.
  ///
  /// In en, this message translates to:
  /// **'If disabled, custom details will only be visible when you view or edit a product.'**
  String get ifDisabledCustomDetailsWillOnlyBeVisibleWhenYouViewOrEditAProduct;

  /// No description provided for @saveGeneralSettings.
  ///
  /// In en, this message translates to:
  /// **'Save General Settings'**
  String get saveGeneralSettings;

  /// No description provided for @definedFields.
  ///
  /// In en, this message translates to:
  /// **'Defined Fields'**
  String get definedFields;

  /// No description provided for @addField.
  ///
  /// In en, this message translates to:
  /// **'Add Field'**
  String get addField;

  /// No description provided for @generalInvoice.
  ///
  /// In en, this message translates to:
  /// **'General & Invoice'**
  String get generalInvoice;

  /// No description provided for @productCustomFields.
  ///
  /// In en, this message translates to:
  /// **'Product Custom Fields'**
  String get productCustomFields;

  /// No description provided for @myProfileBusinesses.
  ///
  /// In en, this message translates to:
  /// **'My Profile & Businesses'**
  String get myProfileBusinesses;

  /// No description provided for @noBusinessesFound.
  ///
  /// In en, this message translates to:
  /// **'No businesses found.'**
  String get noBusinessesFound;

  /// No description provided for @overallAccountSummary.
  ///
  /// In en, this message translates to:
  /// **'Overall Account Summary'**
  String get overallAccountSummary;

  /// No description provided for @aggregateMetricsAcrossAllYourOwnedBusinesses.
  ///
  /// In en, this message translates to:
  /// **'Aggregate metrics across all your owned businesses.'**
  String get aggregateMetricsAcrossAllYourOwnedBusinesses;

  /// No description provided for @activeAccount.
  ///
  /// In en, this message translates to:
  /// **'Active Account'**
  String get activeAccount;

  /// No description provided for @current.
  ///
  /// In en, this message translates to:
  /// **'CURRENT'**
  String get current;

  /// No description provided for @switchToBusiness.
  ///
  /// In en, this message translates to:
  /// **'Switch to Business'**
  String get switchToBusiness;

  /// No description provided for @editBusiness.
  ///
  /// In en, this message translates to:
  /// **'Edit Business'**
  String get editBusiness;

  /// No description provided for @viewDetails.
  ///
  /// In en, this message translates to:
  /// **'View Details'**
  String get viewDetails;

  /// No description provided for @editProfile.
  ///
  /// In en, this message translates to:
  /// **'Edit Profile'**
  String get editProfile;

  /// No description provided for @changePassword.
  ///
  /// In en, this message translates to:
  /// **'Change Password'**
  String get changePassword;

  /// No description provided for @updatePassword.
  ///
  /// In en, this message translates to:
  /// **'Update Password'**
  String get updatePassword;

  /// No description provided for @viewYourUserDetailsAndASummaryOfAllYourBusinesses.
  ///
  /// In en, this message translates to:
  /// **'View your user details and a summary of all your businesses.'**
  String get viewYourUserDetailsAndASummaryOfAllYourBusinesses;

  /// No description provided for @viewProfileBusinesses.
  ///
  /// In en, this message translates to:
  /// **'View Profile & Businesses'**
  String get viewProfileBusinesses;

  /// No description provided for @selectAppLanguage.
  ///
  /// In en, this message translates to:
  /// **'Select app language:'**
  String get selectAppLanguage;

  /// No description provided for @english.
  ///
  /// In en, this message translates to:
  /// **'English'**
  String get english;

  /// No description provided for @unknownKey.
  ///
  /// In en, this message translates to:
  /// **'اردو'**
  String get unknownKey;

  /// No description provided for @protectAccessUsingASecurePassword.
  ///
  /// In en, this message translates to:
  /// **'Protect access using a secure password.'**
  String get protectAccessUsingASecurePassword;

  /// No description provided for @synchronizeYourLocalDataWithTheCloudThisAllowsYouToBackupYourInventoryAndSyncAcrossMultipleDevices.
  ///
  /// In en, this message translates to:
  /// **'Synchronize your local data with the cloud. This allows you to backup your inventory and sync across multiple devices.'**
  String
  get synchronizeYourLocalDataWithTheCloudThisAllowsYouToBackupYourInventoryAndSyncAcrossMultipleDevices;

  /// No description provided for @forceReSyncAll.
  ///
  /// In en, this message translates to:
  /// **'Force Re-sync All'**
  String get forceReSyncAll;

  /// No description provided for @forceReSync.
  ///
  /// In en, this message translates to:
  /// **'Force Re-sync?'**
  String get forceReSync;

  /// No description provided for @proceed.
  ///
  /// In en, this message translates to:
  /// **'Proceed'**
  String get proceed;

  /// No description provided for @logOutOfYourAccountThisWillRemoveYourLocalPinAndRequireYouToLoginWithYourEmailAndPasswordNextTime.
  ///
  /// In en, this message translates to:
  /// **'Log out of your account. This will remove your local PIN and require you to login with your Email and Password next time.'**
  String
  get logOutOfYourAccountThisWillRemoveYourLocalPinAndRequireYouToLoginWithYourEmailAndPasswordNextTime;

  /// No description provided for @logOut.
  ///
  /// In en, this message translates to:
  /// **'Log Out'**
  String get logOut;

  /// No description provided for @logOutAlt.
  ///
  /// In en, this message translates to:
  /// **'Log Out?'**
  String get logOutAlt;

  /// No description provided for @areYouSureYouWantToLogOutYourUnsyncedLocalDataWillBeLost.
  ///
  /// In en, this message translates to:
  /// **'Are you sure you want to log out? Your unsynced local data will be lost.'**
  String get areYouSureYouWantToLogOutYourUnsyncedLocalDataWillBeLost;

  /// No description provided for @businessSecurityDataManagement.
  ///
  /// In en, this message translates to:
  /// **'Business, security & data management'**
  String get businessSecurityDataManagement;

  /// No description provided for @developedByJabiruLabs.
  ///
  /// In en, this message translates to:
  /// **'Developed by Jabiru Labs'**
  String get developedByJabiruLabs;

  /// No description provided for @offlineInventorySystem.
  ///
  /// In en, this message translates to:
  /// **'Offline Inventory System'**
  String get offlineInventorySystem;

  /// No description provided for @myProfile.
  ///
  /// In en, this message translates to:
  /// **'My Profile'**
  String get myProfile;

  /// No description provided for @businessInformation.
  ///
  /// In en, this message translates to:
  /// **'Business Information'**
  String get businessInformation;

  /// No description provided for @storeName.
  ///
  /// In en, this message translates to:
  /// **'Store Name'**
  String get storeName;

  /// No description provided for @security.
  ///
  /// In en, this message translates to:
  /// **'Security'**
  String get security;

  /// No description provided for @cloudBackupSyncSupabase.
  ///
  /// In en, this message translates to:
  /// **'Cloud Backup & Sync (Supabase)'**
  String get cloudBackupSyncSupabase;

  /// No description provided for @account.
  ///
  /// In en, this message translates to:
  /// **'Account'**
  String get account;

  /// No description provided for @addStaffMember.
  ///
  /// In en, this message translates to:
  /// **'Add Staff Member'**
  String get addStaffMember;

  /// No description provided for @branchAdmin.
  ///
  /// In en, this message translates to:
  /// **'Branch Admin'**
  String get branchAdmin;

  /// No description provided for @salesman.
  ///
  /// In en, this message translates to:
  /// **'Salesman'**
  String get salesman;

  /// No description provided for @allBranchesSuperAdmin.
  ///
  /// In en, this message translates to:
  /// **'All Branches (Super Admin)'**
  String get allBranchesSuperAdmin;

  /// No description provided for @removeStaffMember.
  ///
  /// In en, this message translates to:
  /// **'Remove Staff Member'**
  String get removeStaffMember;

  /// No description provided for @areYouSureYouWantToRemoveThisStaffMember.
  ///
  /// In en, this message translates to:
  /// **'Are you sure you want to remove this staff member?'**
  String get areYouSureYouWantToRemoveThisStaffMember;

  /// No description provided for @remove.
  ///
  /// In en, this message translates to:
  /// **'Remove'**
  String get remove;

  /// No description provided for @staffManagement.
  ///
  /// In en, this message translates to:
  /// **'Staff Management'**
  String get staffManagement;

  /// No description provided for @noStaffMembersRegisteredYet.
  ///
  /// In en, this message translates to:
  /// **'No staff members registered yet.'**
  String get noStaffMembersRegisteredYet;

  /// No description provided for @email.
  ///
  /// In en, this message translates to:
  /// **'Email'**
  String get email;

  /// No description provided for @phone.
  ///
  /// In en, this message translates to:
  /// **'Phone'**
  String get phone;

  /// No description provided for @deleteItem.
  ///
  /// In en, this message translates to:
  /// **'Delete Item'**
  String get deleteItem;

  /// No description provided for @actions.
  ///
  /// In en, this message translates to:
  /// **'Actions'**
  String get actions;
}

class _AppLocalizationsDelegate
    extends LocalizationsDelegate<AppLocalizations> {
  const _AppLocalizationsDelegate();

  @override
  Future<AppLocalizations> load(Locale locale) {
    return SynchronousFuture<AppLocalizations>(lookupAppLocalizations(locale));
  }

  @override
  bool isSupported(Locale locale) =>
      <String>['en', 'ur'].contains(locale.languageCode);

  @override
  bool shouldReload(_AppLocalizationsDelegate old) => false;
}

AppLocalizations lookupAppLocalizations(Locale locale) {
  // Lookup logic when only language code is specified.
  switch (locale.languageCode) {
    case 'en':
      return AppLocalizationsEn();
    case 'ur':
      return AppLocalizationsUr();
  }

  throw FlutterError(
    'AppLocalizations.delegate failed to load unsupported locale "$locale". This is likely '
    'an issue with the localizations generation tool. Please file an issue '
    'on GitHub with a reproducible sample app and the gen-l10n configuration '
    'that was used.',
  );
}
