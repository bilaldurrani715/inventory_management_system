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

  /// No description provided for @edit.
  ///
  /// In en, this message translates to:
  /// **'Edit'**
  String get edit;

  /// No description provided for @delete.
  ///
  /// In en, this message translates to:
  /// **'Delete'**
  String get delete;

  /// No description provided for @exitApp.
  ///
  /// In en, this message translates to:
  /// **'Exit Application'**
  String get exitApp;

  /// No description provided for @exitAppConfirm.
  ///
  /// In en, this message translates to:
  /// **'Are you sure you want to close the app?'**
  String get exitAppConfirm;

  /// No description provided for @exit.
  ///
  /// In en, this message translates to:
  /// **'Exit'**
  String get exit;

  /// No description provided for @thisYear.
  ///
  /// In en, this message translates to:
  /// **'This Year'**
  String get thisYear;

  /// No description provided for @hideProfit.
  ///
  /// In en, this message translates to:
  /// **'Hide Profit'**
  String get hideProfit;

  /// No description provided for @showProfit.
  ///
  /// In en, this message translates to:
  /// **'Show Profit'**
  String get showProfit;

  /// No description provided for @showProfitSecretRequired.
  ///
  /// In en, this message translates to:
  /// **'Show Profit (Secret Password required)'**
  String get showProfitSecretRequired;

  /// No description provided for @returnVoucher.
  ///
  /// In en, this message translates to:
  /// **'Return Voucher'**
  String get returnVoucher;

  /// No description provided for @returnText.
  ///
  /// In en, this message translates to:
  /// **'RETURN'**
  String get returnText;

  /// No description provided for @rate.
  ///
  /// In en, this message translates to:
  /// **'Rate'**
  String get rate;

  /// No description provided for @containerNo.
  ///
  /// In en, this message translates to:
  /// **'Container'**
  String get containerNo;

  /// No description provided for @converted.
  ///
  /// In en, this message translates to:
  /// **'Converted'**
  String get converted;

  /// No description provided for @sharePdf.
  ///
  /// In en, this message translates to:
  /// **'Share PDF'**
  String get sharePdf;

  /// No description provided for @whatsAppText.
  ///
  /// In en, this message translates to:
  /// **'WhatsApp Text'**
  String get whatsAppText;

  /// No description provided for @reserved.
  ///
  /// In en, this message translates to:
  /// **'RESERVED'**
  String get reserved;

  /// No description provided for @completed.
  ///
  /// In en, this message translates to:
  /// **'COMPLETED'**
  String get completed;

  /// No description provided for @deleteProduct.
  ///
  /// In en, this message translates to:
  /// **'Delete Product'**
  String get deleteProduct;

  /// No description provided for @deleteProductConfirm.
  ///
  /// In en, this message translates to:
  /// **'Are you sure you want to delete'**
  String get deleteProductConfirm;

  /// No description provided for @cannotDeleteProductHasHistory.
  ///
  /// In en, this message translates to:
  /// **'Cannot delete product. It has stock or sale history.'**
  String get cannotDeleteProductHasHistory;

  /// No description provided for @retailPrice.
  ///
  /// In en, this message translates to:
  /// **'Retail Price (MRP)'**
  String get retailPrice;

  /// No description provided for @wholesaleMinQty.
  ///
  /// In en, this message translates to:
  /// **'Wholesale Min Qty'**
  String get wholesaleMinQty;

  /// No description provided for @barcodeSku.
  ///
  /// In en, this message translates to:
  /// **'Barcode / SKU'**
  String get barcodeSku;

  /// No description provided for @selfManufactured.
  ///
  /// In en, this message translates to:
  /// **'Self-Manufactured (In-House)'**
  String get selfManufactured;

  /// No description provided for @selfManufacturedDesc.
  ///
  /// In en, this message translates to:
  /// **'Enable to define raw materials & in-house production'**
  String get selfManufacturedDesc;

  /// No description provided for @rawMaterialsBOM.
  ///
  /// In en, this message translates to:
  /// **'Raw Materials / Recipe (BOM)'**
  String get rawMaterialsBOM;

  /// No description provided for @addMaterial.
  ///
  /// In en, this message translates to:
  /// **'Add Material'**
  String get addMaterial;

  /// No description provided for @noRawMaterialsConfigured.
  ///
  /// In en, this message translates to:
  /// **'No raw materials configured. Click \"+ Add Material\" to select consumed products.'**
  String get noRawMaterialsConfigured;

  /// No description provided for @rawMaterial.
  ///
  /// In en, this message translates to:
  /// **'Raw Material'**
  String get rawMaterial;

  /// No description provided for @qtyPerUnit.
  ///
  /// In en, this message translates to:
  /// **'Qty / 1 Unit'**
  String get qtyPerUnit;

  /// No description provided for @enableSubUnit.
  ///
  /// In en, this message translates to:
  /// **'Enable Sub-Unit (e.g. Retail Box/Bottle)'**
  String get enableSubUnit;

  /// No description provided for @subUnit.
  ///
  /// In en, this message translates to:
  /// **'Sub Unit'**
  String get subUnit;

  /// No description provided for @conversionRate.
  ///
  /// In en, this message translates to:
  /// **'Conversion Rate'**
  String get conversionRate;

  /// No description provided for @howManyInBaseUnit.
  ///
  /// In en, this message translates to:
  /// **'How many in 1 Base Unit?'**
  String get howManyInBaseUnit;

  /// No description provided for @openingStockInitialQty.
  ///
  /// In en, this message translates to:
  /// **'Opening Stock / Initial Qty'**
  String get openingStockInitialQty;

  /// No description provided for @initialManufacturedQtyInStock.
  ///
  /// In en, this message translates to:
  /// **'Initial manufactured qty in stock'**
  String get initialManufacturedQtyInStock;

  /// No description provided for @addProductionStock.
  ///
  /// In en, this message translates to:
  /// **'Add Production / Stock'**
  String get addProductionStock;

  /// No description provided for @quantityToAdd.
  ///
  /// In en, this message translates to:
  /// **'Quantity to Add'**
  String get quantityToAdd;

  /// No description provided for @mfgCostPricePerUnit.
  ///
  /// In en, this message translates to:
  /// **'Mfg / Cost Price per Unit'**
  String get mfgCostPricePerUnit;

  /// No description provided for @batchNoteOptional.
  ///
  /// In en, this message translates to:
  /// **'Batch / Note (Optional)'**
  String get batchNoteOptional;

  /// No description provided for @batchNoteHint.
  ///
  /// In en, this message translates to:
  /// **'e.g. Batch 2 / Production today'**
  String get batchNoteHint;

  /// No description provided for @addStock.
  ///
  /// In en, this message translates to:
  /// **'Add Stock'**
  String get addStock;

  /// No description provided for @addedStockSuccess.
  ///
  /// In en, this message translates to:
  /// **'Added stock successfully'**
  String get addedStockSuccess;

  /// No description provided for @confirmStockZeroOut.
  ///
  /// In en, this message translates to:
  /// **'Confirm Stock Zero-Out'**
  String get confirmStockZeroOut;

  /// No description provided for @makeStockZero.
  ///
  /// In en, this message translates to:
  /// **'Make Stock 0'**
  String get makeStockZero;

  /// No description provided for @reasonAuditNote.
  ///
  /// In en, this message translates to:
  /// **'Reason / Audit Note'**
  String get reasonAuditNote;

  /// No description provided for @reasonZeroOutHint.
  ///
  /// In en, this message translates to:
  /// **'e.g. Physical count zero / Damaged goods / Recount'**
  String get reasonZeroOutHint;

  /// No description provided for @stockZeroedSuccess.
  ///
  /// In en, this message translates to:
  /// **'Stock zeroed out! Audit log saved.'**
  String get stockZeroedSuccess;

  /// No description provided for @stockAdjustedSuccess.
  ///
  /// In en, this message translates to:
  /// **'Stock adjusted successfully!'**
  String get stockAdjustedSuccess;

  /// No description provided for @restoreStock.
  ///
  /// In en, this message translates to:
  /// **'Restore Stock'**
  String get restoreStock;

  /// No description provided for @stockRestoredSuccess.
  ///
  /// In en, this message translates to:
  /// **'Stock restored successfully!'**
  String get stockRestoredSuccess;

  /// No description provided for @zeroOutAdjustStock.
  ///
  /// In en, this message translates to:
  /// **'Zero Out / Adjust Stock'**
  String get zeroOutAdjustStock;

  /// No description provided for @viewDetailsSecretCost.
  ///
  /// In en, this message translates to:
  /// **'View Details & Secret Cost'**
  String get viewDetailsSecretCost;

  /// No description provided for @selfMfg.
  ///
  /// In en, this message translates to:
  /// **'Self-Mfg'**
  String get selfMfg;

  /// No description provided for @sold.
  ///
  /// In en, this message translates to:
  /// **'Sold'**
  String get sold;

  /// No description provided for @used.
  ///
  /// In en, this message translates to:
  /// **'Used'**
  String get used;

  /// No description provided for @totalMfgSold.
  ///
  /// In en, this message translates to:
  /// **'Total Mfg Sold'**
  String get totalMfgSold;

  /// No description provided for @totalDirectSold.
  ///
  /// In en, this message translates to:
  /// **'Total Direct Sold'**
  String get totalDirectSold;

  /// No description provided for @totalUsedInMfg.
  ///
  /// In en, this message translates to:
  /// **'Total Used in Mfg'**
  String get totalUsedInMfg;

  /// No description provided for @totalOutflow.
  ///
  /// In en, this message translates to:
  /// **'Total Outflow (Sold + Mfg)'**
  String get totalOutflow;

  /// No description provided for @tryAdjustingSearch.
  ///
  /// In en, this message translates to:
  /// **'Try adjusting your search or filters'**
  String get tryAdjustingSearch;

  /// No description provided for @reason.
  ///
  /// In en, this message translates to:
  /// **'Reason'**
  String get reason;

  /// No description provided for @update.
  ///
  /// In en, this message translates to:
  /// **'Update'**
  String get update;

  /// No description provided for @recountHint.
  ///
  /// In en, this message translates to:
  /// **'e.g. Recount'**
  String get recountHint;

  /// No description provided for @enterValidQuantity.
  ///
  /// In en, this message translates to:
  /// **'Enter a valid stock quantity (>= 0)'**
  String get enterValidQuantity;

  /// No description provided for @investors.
  ///
  /// In en, this message translates to:
  /// **'Investors'**
  String get investors;

  /// No description provided for @retailPos.
  ///
  /// In en, this message translates to:
  /// **'Retail POS'**
  String get retailPos;

  /// No description provided for @bankAccounts.
  ///
  /// In en, this message translates to:
  /// **'Bank Accounts'**
  String get bankAccounts;

  /// No description provided for @qarzaManagement.
  ///
  /// In en, this message translates to:
  /// **'Qarza Management'**
  String get qarzaManagement;

  /// No description provided for @superAdmin.
  ///
  /// In en, this message translates to:
  /// **'SUPER ADMIN'**
  String get superAdmin;

  /// No description provided for @branchAdminRole.
  ///
  /// In en, this message translates to:
  /// **'BRANCH ADMIN'**
  String get branchAdminRole;

  /// No description provided for @salesmanRole.
  ///
  /// In en, this message translates to:
  /// **'SALESMAN'**
  String get salesmanRole;

  /// No description provided for @noRecoveriesFound.
  ///
  /// In en, this message translates to:
  /// **'No recoveries found for selected period.'**
  String get noRecoveriesFound;

  /// No description provided for @allBillsAccountPayment.
  ///
  /// In en, this message translates to:
  /// **'All Bills (Account Payment)'**
  String get allBillsAccountPayment;

  /// No description provided for @selectBankAccount.
  ///
  /// In en, this message translates to:
  /// **'Select Bank Account'**
  String get selectBankAccount;

  /// No description provided for @customManualBankEntry.
  ///
  /// In en, this message translates to:
  /// **'Custom / Manual Bank Entry'**
  String get customManualBankEntry;

  /// No description provided for @deleteParty.
  ///
  /// In en, this message translates to:
  /// **'Delete Party'**
  String get deleteParty;

  /// No description provided for @deletePartyConfirm.
  ///
  /// In en, this message translates to:
  /// **'Are you sure you want to delete this party?'**
  String get deletePartyConfirm;

  /// No description provided for @cannotDeletePartyHasHistory.
  ///
  /// In en, this message translates to:
  /// **'Cannot delete party. It has transaction history.'**
  String get cannotDeletePartyHasHistory;

  /// No description provided for @openingBalanceOptional.
  ///
  /// In en, this message translates to:
  /// **'Opening Balance (optional)'**
  String get openingBalanceOptional;

  /// No description provided for @whatsAppPhoneNumber.
  ///
  /// In en, this message translates to:
  /// **'WhatsApp / Phone Number'**
  String get whatsAppPhoneNumber;

  /// No description provided for @customMessageOptional.
  ///
  /// In en, this message translates to:
  /// **'Custom Message / Note (Optional)'**
  String get customMessageOptional;

  /// No description provided for @customMessageHint.
  ///
  /// In en, this message translates to:
  /// **'Write a custom note to include in the message (e.g. Please clear balance soon)...'**
  String get customMessageHint;

  /// No description provided for @sendOnWhatsApp.
  ///
  /// In en, this message translates to:
  /// **'Send on WhatsApp'**
  String get sendOnWhatsApp;

  /// No description provided for @couldNotOpenWhatsApp.
  ///
  /// In en, this message translates to:
  /// **'Could not open WhatsApp'**
  String get couldNotOpenWhatsApp;

  /// No description provided for @supplierBatchReport.
  ///
  /// In en, this message translates to:
  /// **'Supplier Batch Report'**
  String get supplierBatchReport;

  /// No description provided for @printStockReport.
  ///
  /// In en, this message translates to:
  /// **'Print Stock Report'**
  String get printStockReport;

  /// No description provided for @noPurchasedProductsFound.
  ///
  /// In en, this message translates to:
  /// **'No purchased products found for this supplier.'**
  String get noPurchasedProductsFound;

  /// No description provided for @shareStatement.
  ///
  /// In en, this message translates to:
  /// **'Share Statement'**
  String get shareStatement;

  /// No description provided for @batchReport.
  ///
  /// In en, this message translates to:
  /// **'Batch Report'**
  String get batchReport;

  /// No description provided for @paymentNoteHint.
  ///
  /// In en, this message translates to:
  /// **'e.g. Received from shop, Online transfer ref, etc.'**
  String get paymentNoteHint;

  /// No description provided for @bankNameHint.
  ///
  /// In en, this message translates to:
  /// **'e.g. Meezan Bank, HBL'**
  String get bankNameHint;

  /// No description provided for @accountNoHint.
  ///
  /// In en, this message translates to:
  /// **'e.g. 010203040506'**
  String get accountNoHint;

  /// No description provided for @referenceNoHint.
  ///
  /// In en, this message translates to:
  /// **'e.g. Cheque # or Online Ref'**
  String get referenceNoHint;

  /// No description provided for @addInvestor.
  ///
  /// In en, this message translates to:
  /// **'Add Investor'**
  String get addInvestor;

  /// No description provided for @investorName.
  ///
  /// In en, this message translates to:
  /// **'Investor Name'**
  String get investorName;

  /// No description provided for @importFromContacts.
  ///
  /// In en, this message translates to:
  /// **'Import from Contacts'**
  String get importFromContacts;

  /// No description provided for @phoneNumberOptional.
  ///
  /// In en, this message translates to:
  /// **'Phone Number (Optional)'**
  String get phoneNumberOptional;

  /// No description provided for @openingCapitalBalanceOptional.
  ///
  /// In en, this message translates to:
  /// **'Opening Capital Balance (Optional)'**
  String get openingCapitalBalanceOptional;

  /// No description provided for @saveInvestor.
  ///
  /// In en, this message translates to:
  /// **'Save Investor'**
  String get saveInvestor;

  /// No description provided for @investorReports.
  ///
  /// In en, this message translates to:
  /// **'Investor Reports'**
  String get investorReports;

  /// No description provided for @searchInvestorsHint.
  ///
  /// In en, this message translates to:
  /// **'Search investors by name or phone...'**
  String get searchInvestorsHint;

  /// No description provided for @addFirstInvestor.
  ///
  /// In en, this message translates to:
  /// **'Add First Investor'**
  String get addFirstInvestor;

  /// No description provided for @registeredPartners.
  ///
  /// In en, this message translates to:
  /// **'Registered partners'**
  String get registeredPartners;

  /// No description provided for @currentCapitalBalance.
  ///
  /// In en, this message translates to:
  /// **'Current capital balance'**
  String get currentCapitalBalance;

  /// No description provided for @cumulativeProfitDistributed.
  ///
  /// In en, this message translates to:
  /// **'Cumulative profit distributed'**
  String get cumulativeProfitDistributed;

  /// No description provided for @viewPartnerStatement.
  ///
  /// In en, this message translates to:
  /// **'View Partner Statement / Report'**
  String get viewPartnerStatement;

  /// No description provided for @deposit.
  ///
  /// In en, this message translates to:
  /// **'Deposit'**
  String get deposit;

  /// No description provided for @withdrawal.
  ///
  /// In en, this message translates to:
  /// **'Withdrawal'**
  String get withdrawal;

  /// No description provided for @noTransactionsFound.
  ///
  /// In en, this message translates to:
  /// **'No Transactions Found'**
  String get noTransactionsFound;

  /// No description provided for @productSaleAttributes.
  ///
  /// In en, this message translates to:
  /// **'Product Sale Attributes'**
  String get productSaleAttributes;

  /// No description provided for @saveDetails.
  ///
  /// In en, this message translates to:
  /// **'Save Details'**
  String get saveDetails;

  /// No description provided for @customerAllocation.
  ///
  /// In en, this message translates to:
  /// **'Customer Allocation'**
  String get customerAllocation;

  /// No description provided for @newClient.
  ///
  /// In en, this message translates to:
  /// **'New Client'**
  String get newClient;

  /// No description provided for @searchCustomerHint.
  ///
  /// In en, this message translates to:
  /// **'Search by name, phone or CNIC...'**
  String get searchCustomerHint;

  /// No description provided for @walkInCustomerCash.
  ///
  /// In en, this message translates to:
  /// **'Walk-in Customer (Cash)'**
  String get walkInCustomerCash;

  /// No description provided for @noCustomersFound.
  ///
  /// In en, this message translates to:
  /// **'No customers found'**
  String get noCustomersFound;

  /// No description provided for @applyPrice.
  ///
  /// In en, this message translates to:
  /// **'Apply Price'**
  String get applyPrice;

  /// No description provided for @clearCartConfirm.
  ///
  /// In en, this message translates to:
  /// **'Are you sure you want to discard all items in the current cart?'**
  String get clearCartConfirm;

  /// No description provided for @clearAll.
  ///
  /// In en, this message translates to:
  /// **'Clear All'**
  String get clearAll;

  /// No description provided for @cartIsEmpty.
  ///
  /// In en, this message translates to:
  /// **'Cart is empty. Add products before checking out.'**
  String get cartIsEmpty;

  /// No description provided for @invoiceBillRequired.
  ///
  /// In en, this message translates to:
  /// **'Invoice/Bill number is required.'**
  String get invoiceBillRequired;

  /// No description provided for @totalInvoicesCompleted.
  ///
  /// In en, this message translates to:
  /// **'Total Invoices Completed'**
  String get totalInvoicesCompleted;

  /// No description provided for @deleteExpenseConfirm.
  ///
  /// In en, this message translates to:
  /// **'Are you sure you want to delete this expense?'**
  String get deleteExpenseConfirm;

  /// No description provided for @typeTemporaryName.
  ///
  /// In en, this message translates to:
  /// **'Type temporary name or search...'**
  String get typeTemporaryName;

  /// No description provided for @selectFromSavedList.
  ///
  /// In en, this message translates to:
  /// **'Select from Saved List'**
  String get selectFromSavedList;

  /// No description provided for @saveNewPartyPermanent.
  ///
  /// In en, this message translates to:
  /// **'Save New Party to Database (Permanent)'**
  String get saveNewPartyPermanent;

  /// No description provided for @selectFromSavedProducts.
  ///
  /// In en, this message translates to:
  /// **'Select from Saved Products'**
  String get selectFromSavedProducts;

  /// No description provided for @previousAmountBalance.
  ///
  /// In en, this message translates to:
  /// **'Previous Amount / Balance'**
  String get previousAmountBalance;

  /// No description provided for @receivedAdvanceAmount.
  ///
  /// In en, this message translates to:
  /// **'Received / Advance Amount'**
  String get receivedAdvanceAmount;

  /// No description provided for @statementPreview.
  ///
  /// In en, this message translates to:
  /// **'Statement Preview'**
  String get statementPreview;

  /// No description provided for @statement.
  ///
  /// In en, this message translates to:
  /// **'Statement'**
  String get statement;

  /// No description provided for @noBillBreakdown.
  ///
  /// In en, this message translates to:
  /// **'No individual bill breakdown available.'**
  String get noBillBreakdown;

  /// No description provided for @physicalCash.
  ///
  /// In en, this message translates to:
  /// **'Physical Cash'**
  String get physicalCash;

  /// No description provided for @currentPhysicalCash.
  ///
  /// In en, this message translates to:
  /// **'Current physical cash balance'**
  String get currentPhysicalCash;

  /// No description provided for @periodReceipts.
  ///
  /// In en, this message translates to:
  /// **'Period receipts'**
  String get periodReceipts;

  /// No description provided for @periodPayments.
  ///
  /// In en, this message translates to:
  /// **'Period payments'**
  String get periodPayments;

  /// No description provided for @periodNet.
  ///
  /// In en, this message translates to:
  /// **'Period net (In - Out)'**
  String get periodNet;

  /// No description provided for @transferFunds.
  ///
  /// In en, this message translates to:
  /// **'Transfer Funds'**
  String get transferFunds;

  /// No description provided for @cannotDeleteAccount.
  ///
  /// In en, this message translates to:
  /// **'Cannot Delete Account'**
  String get cannotDeleteAccount;

  /// No description provided for @deleteBankAccountConfirm.
  ///
  /// In en, this message translates to:
  /// **'Are you sure you want to delete this bank account?'**
  String get deleteBankAccountConfirm;

  /// No description provided for @accountTitle.
  ///
  /// In en, this message translates to:
  /// **'Account Title'**
  String get accountTitle;

  /// No description provided for @accountNumber.
  ///
  /// In en, this message translates to:
  /// **'Account Number'**
  String get accountNumber;

  /// No description provided for @initialBalance.
  ///
  /// In en, this message translates to:
  /// **'Initial Balance'**
  String get initialBalance;

  /// No description provided for @noBankAccountsFound.
  ///
  /// In en, this message translates to:
  /// **'No bank accounts found.'**
  String get noBankAccountsFound;

  /// No description provided for @noDirectSalesFound.
  ///
  /// In en, this message translates to:
  /// **'No direct sales found'**
  String get noDirectSalesFound;

  /// No description provided for @deleteDirectSaleConfirm.
  ///
  /// In en, this message translates to:
  /// **'Are you sure you want to delete this record?'**
  String get deleteDirectSaleConfirm;

  /// No description provided for @bankReports.
  ///
  /// In en, this message translates to:
  /// **'Bank Reports'**
  String get bankReports;

  /// No description provided for @bankReportsDesc.
  ///
  /// In en, this message translates to:
  /// **'Daily, Weekly, Monthly bank summaries'**
  String get bankReportsDesc;

  /// No description provided for @investorReportsDesc.
  ///
  /// In en, this message translates to:
  /// **'Investment, profit, payout & product performance'**
  String get investorReportsDesc;

  /// No description provided for @supplierBatchReportDesc.
  ///
  /// In en, this message translates to:
  /// **'Batch-wise supplier purchases & stock'**
  String get supplierBatchReportDesc;

  /// No description provided for @loginPassword.
  ///
  /// In en, this message translates to:
  /// **'Login Password'**
  String get loginPassword;

  /// No description provided for @secretCodeOptional.
  ///
  /// In en, this message translates to:
  /// **'Secret Code (Optional, for Edit/Delete actions)'**
  String get secretCodeOptional;

  /// No description provided for @role.
  ///
  /// In en, this message translates to:
  /// **'Role'**
  String get role;

  /// No description provided for @assignBranchBusiness.
  ///
  /// In en, this message translates to:
  /// **'Assign Branch/Business'**
  String get assignBranchBusiness;

  /// No description provided for @newPassword.
  ///
  /// In en, this message translates to:
  /// **'New Password'**
  String get newPassword;

  /// No description provided for @confirmPassword.
  ///
  /// In en, this message translates to:
  /// **'Confirm Password'**
  String get confirmPassword;

  /// No description provided for @deleteStaff.
  ///
  /// In en, this message translates to:
  /// **'Delete Staff'**
  String get deleteStaff;

  /// No description provided for @permanentDelete.
  ///
  /// In en, this message translates to:
  /// **'Permanent Delete'**
  String get permanentDelete;

  /// No description provided for @salesInvoicePreferences.
  ///
  /// In en, this message translates to:
  /// **'Sales & Invoice Preferences'**
  String get salesInvoicePreferences;

  /// No description provided for @showProductUnitInInvoice.
  ///
  /// In en, this message translates to:
  /// **'Show Product Unit in Invoice / Receipt?'**
  String get showProductUnitInInvoice;

  /// No description provided for @showProductDiscountInApp.
  ///
  /// In en, this message translates to:
  /// **'Show Product Discount (% / Rs) in App?'**
  String get showProductDiscountInApp;

  /// No description provided for @showPreviousNetBalanceInvoice.
  ///
  /// In en, this message translates to:
  /// **'Show Previous & Net Balance in Printed Invoices?'**
  String get showPreviousNetBalanceInvoice;

  /// No description provided for @showSalesmanInInvoice.
  ///
  /// In en, this message translates to:
  /// **'Show Salesman in Printed Invoices?'**
  String get showSalesmanInInvoice;

  /// No description provided for @requireSecretPasswordProfit.
  ///
  /// In en, this message translates to:
  /// **'Require Secret Password for Dashboard Profit?'**
  String get requireSecretPasswordProfit;

  /// No description provided for @showInvestorsModule.
  ///
  /// In en, this message translates to:
  /// **'Show Investors Module in App?'**
  String get showInvestorsModule;

  /// No description provided for @showQarzaModule.
  ///
  /// In en, this message translates to:
  /// **'Show Qarza / Loan Management Module?'**
  String get showQarzaModule;

  /// No description provided for @showDirectSalesModule.
  ///
  /// In en, this message translates to:
  /// **'Show Direct Sales Module in App?'**
  String get showDirectSalesModule;

  /// No description provided for @enableRoleBasedAccess.
  ///
  /// In en, this message translates to:
  /// **'Enable Role-Based Access & Staff Management?'**
  String get enableRoleBasedAccess;

  /// No description provided for @enableStockAdjustment.
  ///
  /// In en, this message translates to:
  /// **'Enable Stock Zero-Out & Adjustment?'**
  String get enableStockAdjustment;

  /// No description provided for @businessName.
  ///
  /// In en, this message translates to:
  /// **'Business Name'**
  String get businessName;

  /// No description provided for @create.
  ///
  /// In en, this message translates to:
  /// **'Create'**
  String get create;

  /// No description provided for @recoveryPdfRange.
  ///
  /// In en, this message translates to:
  /// **'Recovery PDF (Range)'**
  String get recoveryPdfRange;

  /// No description provided for @recoveryReportPeriod.
  ///
  /// In en, this message translates to:
  /// **'Recovery Report (Period)'**
  String get recoveryReportPeriod;

  /// No description provided for @recoveryPdf.
  ///
  /// In en, this message translates to:
  /// **'Recovery PDF'**
  String get recoveryPdf;

  /// No description provided for @printRecoverySheet.
  ///
  /// In en, this message translates to:
  /// **'Print Recovery Sheet'**
  String get printRecoverySheet;

  /// No description provided for @toPayAdvance.
  ///
  /// In en, this message translates to:
  /// **'To Pay (Advance)'**
  String get toPayAdvance;

  /// No description provided for @toReceiveAdvance.
  ///
  /// In en, this message translates to:
  /// **'To Receive (Advance)'**
  String get toReceiveAdvance;

  /// No description provided for @refund.
  ///
  /// In en, this message translates to:
  /// **'Refund'**
  String get refund;

  /// No description provided for @viewLedger.
  ///
  /// In en, this message translates to:
  /// **'View Ledger'**
  String get viewLedger;

  /// No description provided for @receivePayment.
  ///
  /// In en, this message translates to:
  /// **'Receive Payment'**
  String get receivePayment;

  /// No description provided for @paySupplier.
  ///
  /// In en, this message translates to:
  /// **'Pay Supplier'**
  String get paySupplier;

  /// No description provided for @advanceCredit.
  ///
  /// In en, this message translates to:
  /// **'Advance Credit'**
  String get advanceCredit;

  /// No description provided for @advanceDebit.
  ///
  /// In en, this message translates to:
  /// **'Advance'**
  String get advanceDebit;

  /// No description provided for @totalReceivable.
  ///
  /// In en, this message translates to:
  /// **'Total Receivable:'**
  String get totalReceivable;

  /// No description provided for @totalPayable.
  ///
  /// In en, this message translates to:
  /// **'Total Payable:'**
  String get totalPayable;

  /// No description provided for @overAmount.
  ///
  /// In en, this message translates to:
  /// **'Over amount'**
  String get overAmount;

  /// No description provided for @overAmountAdjustNoticeRest.
  ///
  /// In en, this message translates to:
  /// **'will adjust against other pending bills or save as advance.'**
  String get overAmountAdjustNoticeRest;

  /// No description provided for @errorSavingPayment.
  ///
  /// In en, this message translates to:
  /// **'Error saving payment'**
  String get errorSavingPayment;

  /// No description provided for @enterValidNumber.
  ///
  /// In en, this message translates to:
  /// **'Enter a valid number'**
  String get enterValidNumber;

  /// No description provided for @totalSalesColon.
  ///
  /// In en, this message translates to:
  /// **'Total Sales:'**
  String get totalSalesColon;

  /// No description provided for @totalPurchasesColon.
  ///
  /// In en, this message translates to:
  /// **'Total Purchases:'**
  String get totalPurchasesColon;

  /// No description provided for @totalReceivedColon.
  ///
  /// In en, this message translates to:
  /// **'Total Received:'**
  String get totalReceivedColon;

  /// No description provided for @totalPaidColon.
  ///
  /// In en, this message translates to:
  /// **'Total Paid:'**
  String get totalPaidColon;

  /// No description provided for @totalReceived.
  ///
  /// In en, this message translates to:
  /// **'Total Received'**
  String get totalReceived;

  /// No description provided for @totalPaid.
  ///
  /// In en, this message translates to:
  /// **'Total Paid'**
  String get totalPaid;

  /// No description provided for @balanceColon.
  ///
  /// In en, this message translates to:
  /// **'Balance:'**
  String get balanceColon;

  /// No description provided for @payableOrAdvance.
  ///
  /// In en, this message translates to:
  /// **'Payable / Advance:'**
  String get payableOrAdvance;

  /// No description provided for @receivableOrAdvance.
  ///
  /// In en, this message translates to:
  /// **'Receivable / Advance:'**
  String get receivableOrAdvance;

  /// No description provided for @shareOnWhatsApp.
  ///
  /// In en, this message translates to:
  /// **'Share on WhatsApp'**
  String get shareOnWhatsApp;

  /// No description provided for @lumpSumSettlement.
  ///
  /// In en, this message translates to:
  /// **'Lump Sum Settlement'**
  String get lumpSumSettlement;

  /// No description provided for @billsPaidAgainstPayment.
  ///
  /// In en, this message translates to:
  /// **'Bills Paid Against This Payment'**
  String get billsPaidAgainstPayment;

  /// No description provided for @noIndividualBillBreakdown.
  ///
  /// In en, this message translates to:
  /// **'No individual bill breakdown available.'**
  String get noIndividualBillBreakdown;

  /// No description provided for @lumpSum.
  ///
  /// In en, this message translates to:
  /// **'Lump Sum'**
  String get lumpSum;

  /// No description provided for @tapToViewBreakdown.
  ///
  /// In en, this message translates to:
  /// **'Tap to view'**
  String get tapToViewBreakdown;

  /// No description provided for @settledBillsBreakdown.
  ///
  /// In en, this message translates to:
  /// **'settled bills breakdown'**
  String get settledBillsBreakdown;

  /// No description provided for @bills.
  ///
  /// In en, this message translates to:
  /// **'Bills'**
  String get bills;

  /// No description provided for @deleteEntry.
  ///
  /// In en, this message translates to:
  /// **'Delete entry'**
  String get deleteEntry;

  /// No description provided for @stockSummaryOnlyForSuppliers.
  ///
  /// In en, this message translates to:
  /// **'Stock summary is only available for suppliers.'**
  String get stockSummaryOnlyForSuppliers;

  /// No description provided for @noBatchData.
  ///
  /// In en, this message translates to:
  /// **'No batch data'**
  String get noBatchData;

  /// No description provided for @purchased.
  ///
  /// In en, this message translates to:
  /// **'Purchased'**
  String get purchased;

  /// No description provided for @audit.
  ///
  /// In en, this message translates to:
  /// **'Audit'**
  String get audit;

  /// No description provided for @editInvoice.
  ///
  /// In en, this message translates to:
  /// **'Edit Invoice'**
  String get editInvoice;

  /// No description provided for @typeCaps.
  ///
  /// In en, this message translates to:
  /// **'TYPE'**
  String get typeCaps;

  /// No description provided for @productCaps.
  ///
  /// In en, this message translates to:
  /// **'PRODUCT'**
  String get productCaps;

  /// No description provided for @billCaps.
  ///
  /// In en, this message translates to:
  /// **'BILL'**
  String get billCaps;

  /// No description provided for @qtyCaps.
  ///
  /// In en, this message translates to:
  /// **'QTY'**
  String get qtyCaps;

  /// No description provided for @unitPriceCaps.
  ///
  /// In en, this message translates to:
  /// **'UNIT PRICE'**
  String get unitPriceCaps;

  /// No description provided for @itemTotalCaps.
  ///
  /// In en, this message translates to:
  /// **'ITEM TOTAL'**
  String get itemTotalCaps;

  /// No description provided for @labourCaps.
  ///
  /// In en, this message translates to:
  /// **'LABOUR'**
  String get labourCaps;

  /// No description provided for @transportCaps.
  ///
  /// In en, this message translates to:
  /// **'TRANSPORT'**
  String get transportCaps;

  /// No description provided for @billTotalCaps.
  ///
  /// In en, this message translates to:
  /// **'BILL TOTAL'**
  String get billTotalCaps;

  /// No description provided for @actionCaps.
  ///
  /// In en, this message translates to:
  /// **'ACTION'**
  String get actionCaps;

  /// No description provided for @saleReturn.
  ///
  /// In en, this message translates to:
  /// **'SALE RETURN'**
  String get saleReturn;

  /// No description provided for @purchaseReturn.
  ///
  /// In en, this message translates to:
  /// **'PURCHASE RETURN'**
  String get purchaseReturn;

  /// No description provided for @saleCaps.
  ///
  /// In en, this message translates to:
  /// **'SALE'**
  String get saleCaps;

  /// No description provided for @purchaseContra.
  ///
  /// In en, this message translates to:
  /// **'PURCHASE (CONTRA)'**
  String get purchaseContra;

  /// No description provided for @purchaseCaps.
  ///
  /// In en, this message translates to:
  /// **'PURCHASE'**
  String get purchaseCaps;

  /// No description provided for @container.
  ///
  /// In en, this message translates to:
  /// **'Container'**
  String get container;

  /// No description provided for @billTotal.
  ///
  /// In en, this message translates to:
  /// **'Bill Total'**
  String get billTotal;

  /// No description provided for @labour.
  ///
  /// In en, this message translates to:
  /// **'Labour'**
  String get labour;

  /// No description provided for @transport.
  ///
  /// In en, this message translates to:
  /// **'Transport'**
  String get transport;

  /// No description provided for @item.
  ///
  /// In en, this message translates to:
  /// **'Item'**
  String get item;

  /// No description provided for @status.
  ///
  /// In en, this message translates to:
  /// **'Status'**
  String get status;

  /// No description provided for @note.
  ///
  /// In en, this message translates to:
  /// **'Note'**
  String get note;

  /// No description provided for @error.
  ///
  /// In en, this message translates to:
  /// **'Error'**
  String get error;

  /// No description provided for @customerNameRequired.
  ///
  /// In en, this message translates to:
  /// **'Customer Name *'**
  String get customerNameRequired;

  /// No description provided for @supplierNameRequired.
  ///
  /// In en, this message translates to:
  /// **'Supplier Name *'**
  String get supplierNameRequired;

  /// No description provided for @importContact.
  ///
  /// In en, this message translates to:
  /// **'Import Contact'**
  String get importContact;

  /// No description provided for @fatherNameOptional.
  ///
  /// In en, this message translates to:
  /// **'Father\'s Name (optional)'**
  String get fatherNameOptional;

  /// No description provided for @fatherNameRequiredField.
  ///
  /// In en, this message translates to:
  /// **'Father\'s Name *'**
  String get fatherNameRequiredField;

  /// No description provided for @fatherNameRequired.
  ///
  /// In en, this message translates to:
  /// **'Father\'s name is required for this business'**
  String get fatherNameRequired;

  /// No description provided for @cnicOptional.
  ///
  /// In en, this message translates to:
  /// **'CNIC / National ID (optional)'**
  String get cnicOptional;

  /// No description provided for @cnicRequiredField.
  ///
  /// In en, this message translates to:
  /// **'CNIC / National ID *'**
  String get cnicRequiredField;

  /// No description provided for @cnicRequired.
  ///
  /// In en, this message translates to:
  /// **'CNIC / National ID is required for this business'**
  String get cnicRequired;

  /// No description provided for @enterAddress.
  ///
  /// In en, this message translates to:
  /// **'Enter address'**
  String get enterAddress;

  /// No description provided for @investor.
  ///
  /// In en, this message translates to:
  /// **'Investor'**
  String get investor;

  /// No description provided for @trackInvestorsSubtitle.
  ///
  /// In en, this message translates to:
  /// **'Track investor accounts, capital investments & profit distributions'**
  String get trackInvestorsSubtitle;

  /// No description provided for @noInvestorsMatching.
  ///
  /// In en, this message translates to:
  /// **'No investors matching'**
  String get noInvestorsMatching;

  /// No description provided for @noInvestorsRegistered.
  ///
  /// In en, this message translates to:
  /// **'No Investors Registered'**
  String get noInvestorsRegistered;

  /// No description provided for @addInvestmentPartnersSubtitle.
  ///
  /// In en, this message translates to:
  /// **'Add your investment partners to manage profit shares & balances.'**
  String get addInvestmentPartnersSubtitle;

  /// No description provided for @totalInvestors.
  ///
  /// In en, this message translates to:
  /// **'Total Investors'**
  String get totalInvestors;

  /// No description provided for @totalInvestorAmount.
  ///
  /// In en, this message translates to:
  /// **'Total Investor Amount'**
  String get totalInvestorAmount;

  /// No description provided for @totalInvestorProfit.
  ///
  /// In en, this message translates to:
  /// **'Total Investor Profit'**
  String get totalInvestorProfit;

  /// No description provided for @noPhoneProvided.
  ///
  /// In en, this message translates to:
  /// **'No phone provided'**
  String get noPhoneProvided;

  /// No description provided for @investorReport.
  ///
  /// In en, this message translates to:
  /// **'Investor Report'**
  String get investorReport;

  /// No description provided for @depositUpper.
  ///
  /// In en, this message translates to:
  /// **'DEPOSIT'**
  String get depositUpper;

  /// No description provided for @withdrawalUpper.
  ///
  /// In en, this message translates to:
  /// **'WITHDRAWAL'**
  String get withdrawalUpper;

  /// No description provided for @profitUpper.
  ///
  /// In en, this message translates to:
  /// **'PROFIT'**
  String get profitUpper;

  /// No description provided for @shareReport.
  ///
  /// In en, this message translates to:
  /// **'Share Report'**
  String get shareReport;

  /// No description provided for @noInvestorsFound.
  ///
  /// In en, this message translates to:
  /// **'No Investors Found'**
  String get noInvestorsFound;

  /// No description provided for @addInvestorsInInvestorsSection.
  ///
  /// In en, this message translates to:
  /// **'Add investors in the Investors section to view their financial reports.'**
  String get addInvestorsInInvestorsSection;

  /// No description provided for @goToInvestors.
  ///
  /// In en, this message translates to:
  /// **'Go to Investors'**
  String get goToInvestors;

  /// No description provided for @investorFinancialStockReport.
  ///
  /// In en, this message translates to:
  /// **'Investor Financial & Stock Report'**
  String get investorFinancialStockReport;

  /// No description provided for @detailedInvestmentProfitPayoutAnalysis.
  ///
  /// In en, this message translates to:
  /// **'Detailed investment, profit, payout, and product analysis'**
  String get detailedInvestmentProfitPayoutAnalysis;

  /// No description provided for @pdfPreview.
  ///
  /// In en, this message translates to:
  /// **'PDF Preview'**
  String get pdfPreview;

  /// No description provided for @selectInvestor.
  ///
  /// In en, this message translates to:
  /// **'Select Investor'**
  String get selectInvestor;

  /// No description provided for @datePeriodColon.
  ///
  /// In en, this message translates to:
  /// **'Date Period:'**
  String get datePeriodColon;

  /// No description provided for @last7Days.
  ///
  /// In en, this message translates to:
  /// **'Last 7 Days'**
  String get last7Days;

  /// No description provided for @last15Days.
  ///
  /// In en, this message translates to:
  /// **'Last 15 Days'**
  String get last15Days;

  /// No description provided for @customRange.
  ///
  /// In en, this message translates to:
  /// **'Custom Range'**
  String get customRange;

  /// No description provided for @totalInvested.
  ///
  /// In en, this message translates to:
  /// **'Total Invested'**
  String get totalInvested;

  /// No description provided for @totalProfit.
  ///
  /// In en, this message translates to:
  /// **'Total Profit'**
  String get totalProfit;

  /// No description provided for @paybackWithdrawn.
  ///
  /// In en, this message translates to:
  /// **'Payback / Withdrawn'**
  String get paybackWithdrawn;

  /// No description provided for @currentNetTotal.
  ///
  /// In en, this message translates to:
  /// **'Current Net Total'**
  String get currentNetTotal;

  /// No description provided for @dateWiseHistory.
  ///
  /// In en, this message translates to:
  /// **'Date-wise History'**
  String get dateWiseHistory;

  /// No description provided for @productBreakdown.
  ///
  /// In en, this message translates to:
  /// **'Product Breakdown'**
  String get productBreakdown;

  /// No description provided for @noTransactionsInThisPeriod.
  ///
  /// In en, this message translates to:
  /// **'No transactions in this period'**
  String get noTransactionsInThisPeriod;

  /// No description provided for @noDescription.
  ///
  /// In en, this message translates to:
  /// **'No Description'**
  String get noDescription;

  /// No description provided for @balColon.
  ///
  /// In en, this message translates to:
  /// **'Bal:'**
  String get balColon;

  /// No description provided for @noProductStockBatchesLinked.
  ///
  /// In en, this message translates to:
  /// **'No product stock batches linked to this investor'**
  String get noProductStockBatchesLinked;

  /// No description provided for @batchColon.
  ///
  /// In en, this message translates to:
  /// **'Batch:'**
  String get batchColon;

  /// No description provided for @salesRevenue.
  ///
  /// In en, this message translates to:
  /// **'Sales Revenue'**
  String get salesRevenue;

  /// No description provided for @realizedProfit.
  ///
  /// In en, this message translates to:
  /// **'Realized Profit'**
  String get realizedProfit;

  /// No description provided for @investment.
  ///
  /// In en, this message translates to:
  /// **'Investment'**
  String get investment;

  /// No description provided for @noProductFoundForBarcode.
  ///
  /// In en, this message translates to:
  /// **'No product found for barcode:'**
  String get noProductFoundForBarcode;

  /// No description provided for @productSaleAttributesDesc.
  ///
  /// In en, this message translates to:
  /// **'These attributes are recorded on this sale invoice only without altering catalog inventory.'**
  String get productSaleAttributesDesc;

  /// No description provided for @defaultCashCounterCheckout.
  ///
  /// In en, this message translates to:
  /// **'Default cash counter checkout'**
  String get defaultCashCounterCheckout;

  /// No description provided for @oneTimeDetailsAdded.
  ///
  /// In en, this message translates to:
  /// **'One-Time Details Added'**
  String get oneTimeDetailsAdded;

  /// No description provided for @editBillInfo.
  ///
  /// In en, this message translates to:
  /// **'Edit Bill Info'**
  String get editBillInfo;

  /// No description provided for @addBillInfo.
  ///
  /// In en, this message translates to:
  /// **'+ Add Bill Info'**
  String get addBillInfo;

  /// No description provided for @enterQuantityColon.
  ///
  /// In en, this message translates to:
  /// **'Enter Quantity:'**
  String get enterQuantityColon;

  /// No description provided for @enterQuantityInUnitDesc.
  ///
  /// In en, this message translates to:
  /// **'Enter quantity (decimals allowed, e.g. 0.5, 2.5, 3.5):'**
  String get enterQuantityInUnitDesc;

  /// No description provided for @quickPresetsColon.
  ///
  /// In en, this message translates to:
  /// **'Quick Presets:'**
  String get quickPresetsColon;

  /// No description provided for @editUnitPrice.
  ///
  /// In en, this message translates to:
  /// **'Edit Unit Price'**
  String get editUnitPrice;

  /// No description provided for @catalogPriceColon.
  ///
  /// In en, this message translates to:
  /// **'Catalog Price:'**
  String get catalogPriceColon;

  /// No description provided for @resetToCatalogPrice.
  ///
  /// In en, this message translates to:
  /// **'Reset to Catalog Price'**
  String get resetToCatalogPrice;

  /// No description provided for @addToCartColon.
  ///
  /// In en, this message translates to:
  /// **'Add to Cart:'**
  String get addToCartColon;

  /// No description provided for @clearCartQuestion.
  ///
  /// In en, this message translates to:
  /// **'Clear Cart?'**
  String get clearCartQuestion;

  /// No description provided for @saleBillCompletedSuccess.
  ///
  /// In en, this message translates to:
  /// **'Sale bill completed successfully!'**
  String get saleBillCompletedSuccess;

  /// No description provided for @failedToCompleteSale.
  ///
  /// In en, this message translates to:
  /// **'Failed to complete sale:'**
  String get failedToCompleteSale;

  /// No description provided for @todaysRetailRegister.
  ///
  /// In en, this message translates to:
  /// **'Today\'s Retail Register'**
  String get todaysRetailRegister;

  /// No description provided for @totalCashCounterRevenue.
  ///
  /// In en, this message translates to:
  /// **'Total Cash Counter Revenue'**
  String get totalCashCounterRevenue;

  /// No description provided for @todaysCounterSummary.
  ///
  /// In en, this message translates to:
  /// **'Today\'s Counter Summary'**
  String get todaysCounterSummary;

  /// No description provided for @refreshProducts.
  ///
  /// In en, this message translates to:
  /// **'Refresh Products'**
  String get refreshProducts;

  /// No description provided for @scanBarcodeOrSearchProduct.
  ///
  /// In en, this message translates to:
  /// **'Scan Barcode or Search Product Name...'**
  String get scanBarcodeOrSearchProduct;

  /// No description provided for @noProductsMatchingSearch.
  ///
  /// In en, this message translates to:
  /// **'No products found matching your search.'**
  String get noProductsMatchingSearch;

  /// No description provided for @cartItems.
  ///
  /// In en, this message translates to:
  /// **'Cart Items'**
  String get cartItems;

  /// No description provided for @walkInBill.
  ///
  /// In en, this message translates to:
  /// **'Walk-in Bill'**
  String get walkInBill;

  /// No description provided for @changeCustomer.
  ///
  /// In en, this message translates to:
  /// **'Change'**
  String get changeCustomer;

  /// No description provided for @addWalkInDetailsForBill.
  ///
  /// In en, this message translates to:
  /// **'+ Add Walk-in Details (CNIC, S/O for Bill)'**
  String get addWalkInDetailsForBill;

  /// No description provided for @scanBarcodeOrTapProductDesc.
  ///
  /// In en, this message translates to:
  /// **'Scan barcode or tap a product to add to cart'**
  String get scanBarcodeOrTapProductDesc;

  /// No description provided for @unitTapToToggle.
  ///
  /// In en, this message translates to:
  /// **'Unit: (Tap to toggle)'**
  String get unitTapToToggle;

  /// No description provided for @eachItem.
  ///
  /// In en, this message translates to:
  /// **'each'**
  String get eachItem;

  /// No description provided for @addDetails.
  ///
  /// In en, this message translates to:
  /// **'+ Add Details'**
  String get addDetails;

  /// No description provided for @decreaseQtyTooltip.
  ///
  /// In en, this message translates to:
  /// **'Decrease (removes if <= 1)'**
  String get decreaseQtyTooltip;

  /// No description provided for @typeQuantityTooltip.
  ///
  /// In en, this message translates to:
  /// **'Type quantity manually or click edit for presets'**
  String get typeQuantityTooltip;

  /// No description provided for @increaseQtyTooltip.
  ///
  /// In en, this message translates to:
  /// **'Increase quantity by 1'**
  String get increaseQtyTooltip;

  /// No description provided for @customQtyPresetsTooltip.
  ///
  /// In en, this message translates to:
  /// **'Enter custom quantity & presets'**
  String get customQtyPresetsTooltip;

  /// No description provided for @editUnitPriceTooltip.
  ///
  /// In en, this message translates to:
  /// **'Edit unit price'**
  String get editUnitPriceTooltip;

  /// No description provided for @subtotalColon.
  ///
  /// In en, this message translates to:
  /// **'Subtotal:'**
  String get subtotalColon;

  /// No description provided for @discountColon.
  ///
  /// In en, this message translates to:
  /// **'Discount:'**
  String get discountColon;

  /// No description provided for @totalPayableColon.
  ///
  /// In en, this message translates to:
  /// **'TOTAL PAYABLE:'**
  String get totalPayableColon;

  /// No description provided for @cashReceived.
  ///
  /// In en, this message translates to:
  /// **'Cash Received'**
  String get cashReceived;

  /// No description provided for @exactCash.
  ///
  /// In en, this message translates to:
  /// **'Exact'**
  String get exactCash;

  /// No description provided for @changeReturnToCustomer.
  ///
  /// In en, this message translates to:
  /// **'Change Return to Customer:'**
  String get changeReturnToCustomer;

  /// No description provided for @saveSale.
  ///
  /// In en, this message translates to:
  /// **'Save Sale'**
  String get saveSale;

  /// No description provided for @printThermalReceipt.
  ///
  /// In en, this message translates to:
  /// **'Print Receipt (Thermal)'**
  String get printThermalReceipt;

  /// No description provided for @cartWithCount.
  ///
  /// In en, this message translates to:
  /// **'Cart'**
  String get cartWithCount;

  /// No description provided for @apply.
  ///
  /// In en, this message translates to:
  /// **'Apply'**
  String get apply;

  /// No description provided for @typeToSearch.
  ///
  /// In en, this message translates to:
  /// **'Type to search...'**
  String get typeToSearch;

  /// No description provided for @enterValidPhoneNumber.
  ///
  /// In en, this message translates to:
  /// **'Enter a valid phone number'**
  String get enterValidPhoneNumber;

  /// No description provided for @previousBalanceOptional.
  ///
  /// In en, this message translates to:
  /// **'Previous Balance (optional)'**
  String get previousBalanceOptional;

  /// No description provided for @enterOpeningBalanceIfAny.
  ///
  /// In en, this message translates to:
  /// **'Enter opening balance if any'**
  String get enterOpeningBalanceIfAny;

  /// No description provided for @rawMaterialsRecipe.
  ///
  /// In en, this message translates to:
  /// **'Raw Materials / Recipe (BOM)'**
  String get rawMaterialsRecipe;

  /// No description provided for @enableSubUnitDesc.
  ///
  /// In en, this message translates to:
  /// **'Enable Sub-Unit (e.g. Retail Box/Bottle)'**
  String get enableSubUnitDesc;

  /// No description provided for @howManyInOneBaseUnit.
  ///
  /// In en, this message translates to:
  /// **'How many in 1 Base Unit?'**
  String get howManyInOneBaseUnit;

  /// No description provided for @returns.
  ///
  /// In en, this message translates to:
  /// **'Returns'**
  String get returns;

  /// No description provided for @useUnitConversionCalculator.
  ///
  /// In en, this message translates to:
  /// **'Use Unit Conversion / Calculator'**
  String get useUnitConversionCalculator;

  /// No description provided for @iron.
  ///
  /// In en, this message translates to:
  /// **'Iron'**
  String get iron;

  /// No description provided for @trPlastic.
  ///
  /// In en, this message translates to:
  /// **'TR/Plastic'**
  String get trPlastic;

  /// No description provided for @lengthFeet.
  ///
  /// In en, this message translates to:
  /// **'Length (Feet)'**
  String get lengthFeet;

  /// No description provided for @weightFtKg.
  ///
  /// In en, this message translates to:
  /// **'Weight/Ft (KG)'**
  String get weightFtKg;

  /// No description provided for @baseUnit.
  ///
  /// In en, this message translates to:
  /// **'Base Unit'**
  String get baseUnit;

  /// No description provided for @saleUnit.
  ///
  /// In en, this message translates to:
  /// **'Sale Unit'**
  String get saleUnit;

  /// No description provided for @operation.
  ///
  /// In en, this message translates to:
  /// **'Operation'**
  String get operation;

  /// No description provided for @multiply.
  ///
  /// In en, this message translates to:
  /// **'Multiply (×)'**
  String get multiply;

  /// No description provided for @divide.
  ///
  /// In en, this message translates to:
  /// **'Divide (÷)'**
  String get divide;

  /// No description provided for @conversionFactor.
  ///
  /// In en, this message translates to:
  /// **'Conversion Factor'**
  String get conversionFactor;

  /// No description provided for @fundedByInvestor.
  ///
  /// In en, this message translates to:
  /// **'Funded By (Investor)'**
  String get fundedByInvestor;

  /// No description provided for @selfBusiness.
  ///
  /// In en, this message translates to:
  /// **'Self (Business)'**
  String get selfBusiness;

  /// No description provided for @sellingUnit.
  ///
  /// In en, this message translates to:
  /// **'Selling Unit'**
  String get sellingUnit;

  /// No description provided for @deductTransportFromSupplierBill.
  ///
  /// In en, this message translates to:
  /// **'Deduct Transport from Supplier Bill (Paid on Supplier\'s behalf)'**
  String get deductTransportFromSupplierBill;

  /// No description provided for @transportAdjustedInSupplierLedger.
  ///
  /// In en, this message translates to:
  /// **'Will be credited as paid/adjusted in supplier ledger and excluded from company expenses.'**
  String get transportAdjustedInSupplierLedger;

  /// No description provided for @deductLabourFromSupplierBill.
  ///
  /// In en, this message translates to:
  /// **'Deduct Labour from Supplier Bill (Paid on Supplier\'s behalf)'**
  String get deductLabourFromSupplierBill;

  /// No description provided for @receivedAmount.
  ///
  /// In en, this message translates to:
  /// **'Received Amount'**
  String get receivedAmount;

  /// No description provided for @discountPercentLabel.
  ///
  /// In en, this message translates to:
  /// **'Discount (%)'**
  String get discountPercentLabel;

  /// No description provided for @discountAmountLabel.
  ///
  /// In en, this message translates to:
  /// **'Discount (Rs)'**
  String get discountAmountLabel;

  /// No description provided for @bankAccount.
  ///
  /// In en, this message translates to:
  /// **'Bank Account'**
  String get bankAccount;

  /// No description provided for @noBankAccountsRegisteredDesc.
  ///
  /// In en, this message translates to:
  /// **'No bank accounts registered. Please configure bank accounts in Bank screen.'**
  String get noBankAccountsRegisteredDesc;

  /// No description provided for @chooseBank.
  ///
  /// In en, this message translates to:
  /// **'Choose Bank'**
  String get chooseBank;

  /// No description provided for @chequeRefNoOptional.
  ///
  /// In en, this message translates to:
  /// **'Cheque / Ref No. (Optional)'**
  String get chequeRefNoOptional;

  /// No description provided for @none.
  ///
  /// In en, this message translates to:
  /// **'None'**
  String get none;

  /// No description provided for @searchCustomerSupplier.
  ///
  /// In en, this message translates to:
  /// **'Search Customer / Supplier'**
  String get searchCustomerSupplier;

  /// No description provided for @typePartyNamePhoneOrType.
  ///
  /// In en, this message translates to:
  /// **'Type party name, phone, or type...'**
  String get typePartyNamePhoneOrType;

  /// No description provided for @typeProductName.
  ///
  /// In en, this message translates to:
  /// **'Type product name...'**
  String get typeProductName;

  /// No description provided for @oldBalanceRs.
  ///
  /// In en, this message translates to:
  /// **'Old Balance (Rs)'**
  String get oldBalanceRs;

  /// No description provided for @oldBalanceColon.
  ///
  /// In en, this message translates to:
  /// **'Old Balance:'**
  String get oldBalanceColon;

  /// No description provided for @lessReturnColon.
  ///
  /// In en, this message translates to:
  /// **'Less Return:'**
  String get lessReturnColon;

  /// No description provided for @enterValidOldBalanceOrSelectOption2.
  ///
  /// In en, this message translates to:
  /// **'Please enter a valid old balance amount or select Option 2'**
  String get enterValidOldBalanceOrSelectOption2;

  /// No description provided for @confirmAndSaveReturn.
  ///
  /// In en, this message translates to:
  /// **'Confirm & Save Return'**
  String get confirmAndSaveReturn;

  /// No description provided for @savedSuccessfully.
  ///
  /// In en, this message translates to:
  /// **'saved successfully!'**
  String get savedSuccessfully;

  /// No description provided for @searchCustomerParty.
  ///
  /// In en, this message translates to:
  /// **'Search Customer / Party *'**
  String get searchCustomerParty;

  /// No description provided for @clickToSearchCustomerSupplier.
  ///
  /// In en, this message translates to:
  /// **'Click to search customer or supplier...'**
  String get clickToSearchCustomerSupplier;

  /// No description provided for @clearSelection.
  ///
  /// In en, this message translates to:
  /// **'Clear Selection'**
  String get clearSelection;

  /// No description provided for @availableColon.
  ///
  /// In en, this message translates to:
  /// **'Available:'**
  String get availableColon;

  /// No description provided for @refundCashQuestion.
  ///
  /// In en, this message translates to:
  /// **'Refund Cash?'**
  String get refundCashQuestion;

  /// No description provided for @editingRestrictedForSalesmen.
  ///
  /// In en, this message translates to:
  /// **'Editing transactions is restricted for Salesmen. Please contact the Super Admin.'**
  String get editingRestrictedForSalesmen;

  /// No description provided for @hide.
  ///
  /// In en, this message translates to:
  /// **'Hide'**
  String get hide;

  /// No description provided for @adjustedFromAdvance.
  ///
  /// In en, this message translates to:
  /// **'Adjusted from Advance'**
  String get adjustedFromAdvance;

  /// No description provided for @overAmountAdvance.
  ///
  /// In en, this message translates to:
  /// **'Over Amount (Advance for next bills)'**
  String get overAmountAdvance;

  /// No description provided for @quantity.
  ///
  /// In en, this message translates to:
  /// **'Quantity'**
  String get quantity;

  /// No description provided for @discount.
  ///
  /// In en, this message translates to:
  /// **'Discount'**
  String get discount;

  /// No description provided for @walkIn.
  ///
  /// In en, this message translates to:
  /// **'Walk-in'**
  String get walkIn;

  /// No description provided for @cnic.
  ///
  /// In en, this message translates to:
  /// **'CNIC'**
  String get cnic;

  /// No description provided for @address.
  ///
  /// In en, this message translates to:
  /// **'Address'**
  String get address;

  /// No description provided for @vehicleNoOptional.
  ///
  /// In en, this message translates to:
  /// **'Vehicle No. (Optional)'**
  String get vehicleNoOptional;

  /// No description provided for @vehicleNoExample.
  ///
  /// In en, this message translates to:
  /// **'e.g. LEA-1234 / Truck 5'**
  String get vehicleNoExample;

  /// No description provided for @selectParty.
  ///
  /// In en, this message translates to:
  /// **'Select a party'**
  String get selectParty;

  /// No description provided for @addAtLeastOneItem.
  ///
  /// In en, this message translates to:
  /// **'Add at least one item'**
  String get addAtLeastOneItem;

  /// No description provided for @productNotSelected.
  ///
  /// In en, this message translates to:
  /// **'Product not selected'**
  String get productNotSelected;

  /// No description provided for @quantityGreaterThanZero.
  ///
  /// In en, this message translates to:
  /// **'Quantity must be greater than zero'**
  String get quantityGreaterThanZero;

  /// No description provided for @priceGreaterThanZero.
  ///
  /// In en, this message translates to:
  /// **'Price must be greater than zero'**
  String get priceGreaterThanZero;

  /// No description provided for @batchMustBeSelectedForSale.
  ///
  /// In en, this message translates to:
  /// **'Batch must be selected for sale'**
  String get batchMustBeSelectedForSale;

  /// No description provided for @deductTransportDesc.
  ///
  /// In en, this message translates to:
  /// **'Will be credited as paid/adjusted in supplier ledger and excluded from company expenses.'**
  String get deductTransportDesc;

  /// No description provided for @deductLabourDesc.
  ///
  /// In en, this message translates to:
  /// **'Will be credited as paid/adjusted in supplier ledger and excluded from company expenses.'**
  String get deductLabourDesc;

  /// No description provided for @itemReleasedLocked.
  ///
  /// In en, this message translates to:
  /// **'Item Released (Locked)'**
  String get itemReleasedLocked;

  /// No description provided for @unknownProduct.
  ///
  /// In en, this message translates to:
  /// **'Unknown Product'**
  String get unknownProduct;

  /// No description provided for @batchContainer.
  ///
  /// In en, this message translates to:
  /// **'Batch / Container'**
  String get batchContainer;

  /// No description provided for @walkInCustomerDetailsInvoiceOnly.
  ///
  /// In en, this message translates to:
  /// **'Walk-in Customer Details (Invoice Only)'**
  String get walkInCustomerDetailsInvoiceOnly;

  /// No description provided for @walkInSellerDetailsPurchaseSlipOnly.
  ///
  /// In en, this message translates to:
  /// **'Walk-in Seller Details (Purchase Slip Only)'**
  String get walkInSellerDetailsPurchaseSlipOnly;

  /// No description provided for @customerInfoForInvoice.
  ///
  /// In en, this message translates to:
  /// **'Customer Info (For Invoice)'**
  String get customerInfoForInvoice;

  /// No description provided for @sellerInfoForPurchaseSlip.
  ///
  /// In en, this message translates to:
  /// **'Seller Info (For Purchase Slip)'**
  String get sellerInfoForPurchaseSlip;

  /// No description provided for @addWalkInSellerInfoPurchaseSlip.
  ///
  /// In en, this message translates to:
  /// **'+ Add Walk-in Seller Info (For Purchase Slip)'**
  String get addWalkInSellerInfoPurchaseSlip;

  /// No description provided for @addWalkInCustomerInfoBill.
  ///
  /// In en, this message translates to:
  /// **'+ Add Walk-in Customer Info (For Bill Only)'**
  String get addWalkInCustomerInfoBill;

  /// No description provided for @productSaleAttributesInvoiceOnly.
  ///
  /// In en, this message translates to:
  /// **'Product Sale Attributes (Invoice Only)'**
  String get productSaleAttributesInvoiceOnly;

  /// No description provided for @fullyPaidCannotLowerTotal.
  ///
  /// In en, this message translates to:
  /// **'This transaction is fully paid. You cannot lower the total below the paid amount.'**
  String get fullyPaidCannotLowerTotal;

  /// No description provided for @newTotalCannotBeLessThanPaid.
  ///
  /// In en, this message translates to:
  /// **'New total cannot be less than the already paid amount. Please adjust payments in the party ledger first.'**
  String get newTotalCannotBeLessThanPaid;

  /// No description provided for @billAlreadyExistsChooseUnique.
  ///
  /// In en, this message translates to:
  /// **'Bill number already exists. Please choose a unique bill number.'**
  String get billAlreadyExistsChooseUnique;

  /// No description provided for @addToCart.
  ///
  /// In en, this message translates to:
  /// **'Add to Cart'**
  String get addToCart;

  /// No description provided for @salesmanTracking.
  ///
  /// In en, this message translates to:
  /// **'Salesman Tracking'**
  String get salesmanTracking;

  /// No description provided for @salesmanName.
  ///
  /// In en, this message translates to:
  /// **'Salesman Name'**
  String get salesmanName;

  /// No description provided for @totalSale.
  ///
  /// In en, this message translates to:
  /// **'Total Sale'**
  String get totalSale;

  /// No description provided for @action.
  ///
  /// In en, this message translates to:
  /// **'Action'**
  String get action;

  /// No description provided for @salesmanColon.
  ///
  /// In en, this message translates to:
  /// **'Salesman:'**
  String get salesmanColon;

  /// No description provided for @productsSold.
  ///
  /// In en, this message translates to:
  /// **'Products Sold'**
  String get productsSold;

  /// No description provided for @customerDetails.
  ///
  /// In en, this message translates to:
  /// **'Customer Details'**
  String get customerDetails;

  /// No description provided for @totalUnitsSold.
  ///
  /// In en, this message translates to:
  /// **'Total Units Sold'**
  String get totalUnitsSold;

  /// No description provided for @totalSaleAmount.
  ///
  /// In en, this message translates to:
  /// **'Total Sale Amount'**
  String get totalSaleAmount;

  /// No description provided for @selectAll.
  ///
  /// In en, this message translates to:
  /// **'Select All'**
  String get selectAll;

  /// No description provided for @printPdf.
  ///
  /// In en, this message translates to:
  /// **'Print PDF'**
  String get printPdf;

  /// No description provided for @selShort.
  ///
  /// In en, this message translates to:
  /// **'Sel'**
  String get selShort;

  /// No description provided for @customerName.
  ///
  /// In en, this message translates to:
  /// **'Customer Name'**
  String get customerName;

  /// No description provided for @linkedToTransaction.
  ///
  /// In en, this message translates to:
  /// **'Linked to Transaction'**
  String get linkedToTransaction;

  /// No description provided for @editExpense.
  ///
  /// In en, this message translates to:
  /// **'Edit Expense'**
  String get editExpense;

  /// No description provided for @quotation.
  ///
  /// In en, this message translates to:
  /// **'Quotation'**
  String get quotation;

  /// No description provided for @addParty.
  ///
  /// In en, this message translates to:
  /// **'Add Party'**
  String get addParty;

  /// No description provided for @partyType.
  ///
  /// In en, this message translates to:
  /// **'Party Type'**
  String get partyType;

  /// No description provided for @typeTemporaryNameOrSearchParty.
  ///
  /// In en, this message translates to:
  /// **'Type temporary name or tap search to select saved...'**
  String get typeTemporaryNameOrSearchParty;

  /// No description provided for @phoneOptionalForTemporaryQuotation.
  ///
  /// In en, this message translates to:
  /// **'Phone Number (Optional for Temporary Quotation)'**
  String get phoneOptionalForTemporaryQuotation;

  /// No description provided for @typeTemporaryNameOrSearchProduct.
  ///
  /// In en, this message translates to:
  /// **'Type temporary name or search...'**
  String get typeTemporaryNameOrSearchProduct;

  /// No description provided for @unknown.
  ///
  /// In en, this message translates to:
  /// **'Unknown'**
  String get unknown;

  /// No description provided for @priceColon.
  ///
  /// In en, this message translates to:
  /// **'Price:'**
  String get priceColon;

  /// No description provided for @feet.
  ///
  /// In en, this message translates to:
  /// **'Feet'**
  String get feet;

  /// No description provided for @meter.
  ///
  /// In en, this message translates to:
  /// **'Meter'**
  String get meter;

  /// No description provided for @ton.
  ///
  /// In en, this message translates to:
  /// **'Ton'**
  String get ton;

  /// No description provided for @set.
  ///
  /// In en, this message translates to:
  /// **'Set'**
  String get set;

  /// No description provided for @sets.
  ///
  /// In en, this message translates to:
  /// **'Sets'**
  String get sets;

  /// No description provided for @carton.
  ///
  /// In en, this message translates to:
  /// **'Carton'**
  String get carton;

  /// No description provided for @dozen.
  ///
  /// In en, this message translates to:
  /// **'Dozen (12)'**
  String get dozen;

  /// No description provided for @billQuotationDate.
  ///
  /// In en, this message translates to:
  /// **'Bill / Quotation Date'**
  String get billQuotationDate;

  /// No description provided for @customerSupplierNameCustomOrSelect.
  ///
  /// In en, this message translates to:
  /// **'Customer / Supplier Name (Custom or Select)'**
  String get customerSupplierNameCustomOrSelect;

  /// No description provided for @itemNameCustomOrSelect.
  ///
  /// In en, this message translates to:
  /// **'Item Name (Custom or Select)'**
  String get itemNameCustomOrSelect;

  /// No description provided for @transfer.
  ///
  /// In en, this message translates to:
  /// **'Transfer'**
  String get transfer;

  /// No description provided for @dailyCashFlowSubtitle.
  ///
  /// In en, this message translates to:
  /// **'Daily cash flow, expenses & ledger settlement tracking'**
  String get dailyCashFlowSubtitle;

  /// No description provided for @statementReport.
  ///
  /// In en, this message translates to:
  /// **'Statement / Report'**
  String get statementReport;

  /// No description provided for @dateFilter.
  ///
  /// In en, this message translates to:
  /// **'Date Filter'**
  String get dateFilter;

  /// No description provided for @selectRange.
  ///
  /// In en, this message translates to:
  /// **'Select Range'**
  String get selectRange;

  /// No description provided for @billsPaidAgainstThisPayment.
  ///
  /// In en, this message translates to:
  /// **'Bills Paid Against This Payment'**
  String get billsPaidAgainstThisPayment;

  /// No description provided for @noIndividualBillBreakdownAvailable.
  ///
  /// In en, this message translates to:
  /// **'No individual bill breakdown available.'**
  String get noIndividualBillBreakdownAvailable;

  /// No description provided for @noCashEntriesFound.
  ///
  /// In en, this message translates to:
  /// **'No cash entries found'**
  String get noCashEntriesFound;

  /// No description provided for @lumpSumPaymentBills.
  ///
  /// In en, this message translates to:
  /// **'Lump Sum Payment • {count} Bills'**
  String lumpSumPaymentBills(Object count);

  /// No description provided for @expense.
  ///
  /// In en, this message translates to:
  /// **'Expense'**
  String get expense;

  /// No description provided for @expenseEntry.
  ///
  /// In en, this message translates to:
  /// **'Expense Entry'**
  String get expenseEntry;

  /// No description provided for @investmentDeposit.
  ///
  /// In en, this message translates to:
  /// **'Investment Deposit'**
  String get investmentDeposit;

  /// No description provided for @investorReturnPayout.
  ///
  /// In en, this message translates to:
  /// **'Investor Return / Payout'**
  String get investorReturnPayout;

  /// No description provided for @directCashInflow.
  ///
  /// In en, this message translates to:
  /// **'Direct Cash Inflow'**
  String get directCashInflow;

  /// No description provided for @directCashOutflow.
  ///
  /// In en, this message translates to:
  /// **'Direct Cash Outflow'**
  String get directCashOutflow;

  /// No description provided for @direct.
  ///
  /// In en, this message translates to:
  /// **'Direct'**
  String get direct;

  /// No description provided for @bankAccountsBalance.
  ///
  /// In en, this message translates to:
  /// **'Bank Accounts Balance'**
  String get bankAccountsBalance;

  /// No description provided for @totalBankFunds.
  ///
  /// In en, this message translates to:
  /// **'Total Bank Funds'**
  String get totalBankFunds;

  /// No description provided for @accs.
  ///
  /// In en, this message translates to:
  /// **'Accs'**
  String get accs;

  /// No description provided for @netFlow.
  ///
  /// In en, this message translates to:
  /// **'Net Flow'**
  String get netFlow;

  /// No description provided for @currentPhysicalCashBalance.
  ///
  /// In en, this message translates to:
  /// **'Current physical cash balance'**
  String get currentPhysicalCashBalance;

  /// No description provided for @noBankAccountsLinked.
  ///
  /// In en, this message translates to:
  /// **'No bank accounts linked'**
  String get noBankAccountsLinked;

  /// No description provided for @details.
  ///
  /// In en, this message translates to:
  /// **'Details'**
  String get details;

  /// No description provided for @totalCashIn.
  ///
  /// In en, this message translates to:
  /// **'Total Cash In'**
  String get totalCashIn;

  /// No description provided for @totalCashOut.
  ///
  /// In en, this message translates to:
  /// **'Total Cash Out'**
  String get totalCashOut;

  /// No description provided for @netCashFlow.
  ///
  /// In en, this message translates to:
  /// **'Net Cash Flow'**
  String get netCashFlow;

  /// No description provided for @periodNetInOut.
  ///
  /// In en, this message translates to:
  /// **'Period net (In - Out)'**
  String get periodNetInOut;

  /// No description provided for @amountGreaterThanZero.
  ///
  /// In en, this message translates to:
  /// **'Please enter an amount greater than zero'**
  String get amountGreaterThanZero;

  /// No description provided for @selectDestinationBankAccount.
  ///
  /// In en, this message translates to:
  /// **'Please select a destination bank account'**
  String get selectDestinationBankAccount;

  /// No description provided for @selectSourceBankAccount.
  ///
  /// In en, this message translates to:
  /// **'Please select a source bank account'**
  String get selectSourceBankAccount;

  /// No description provided for @selectBothSourceAndDestinationBankAccounts.
  ///
  /// In en, this message translates to:
  /// **'Please select both source and destination bank accounts'**
  String get selectBothSourceAndDestinationBankAccounts;

  /// No description provided for @sourceAndDestinationCannotBeSame.
  ///
  /// In en, this message translates to:
  /// **'Source and destination bank accounts cannot be the same'**
  String get sourceAndDestinationCannotBeSame;

  /// No description provided for @successfullyTransferred.
  ///
  /// In en, this message translates to:
  /// **'Successfully transferred'**
  String get successfullyTransferred;

  /// No description provided for @accountTransfer.
  ///
  /// In en, this message translates to:
  /// **'Account Transfer'**
  String get accountTransfer;

  /// No description provided for @transferFundsBetweenCashAndBank.
  ///
  /// In en, this message translates to:
  /// **'Transfer funds between Cash and Bank Accounts'**
  String get transferFundsBetweenCashAndBank;

  /// No description provided for @transferAmountUpper.
  ///
  /// In en, this message translates to:
  /// **'TRANSFER AMOUNT'**
  String get transferAmountUpper;

  /// No description provided for @available.
  ///
  /// In en, this message translates to:
  /// **'Available'**
  String get available;

  /// No description provided for @pleaseEnterAmount.
  ///
  /// In en, this message translates to:
  /// **'Please enter amount'**
  String get pleaseEnterAmount;

  /// No description provided for @invalidAmount.
  ///
  /// In en, this message translates to:
  /// **'Invalid amount'**
  String get invalidAmount;

  /// No description provided for @sourceBank.
  ///
  /// In en, this message translates to:
  /// **'Source Bank'**
  String get sourceBank;

  /// No description provided for @targetBank.
  ///
  /// In en, this message translates to:
  /// **'Target Bank'**
  String get targetBank;

  /// No description provided for @noBankAccountsFoundAddFirst.
  ///
  /// In en, this message translates to:
  /// **'No bank accounts found. Please add bank accounts first in Bank Accounts screen.'**
  String get noBankAccountsFoundAddFirst;

  /// No description provided for @depositToBankAccount.
  ///
  /// In en, this message translates to:
  /// **'Deposit To Bank Account'**
  String get depositToBankAccount;

  /// No description provided for @withdrawFromBankAccount.
  ///
  /// In en, this message translates to:
  /// **'Withdraw From Bank Account'**
  String get withdrawFromBankAccount;

  /// No description provided for @fromBankAccount.
  ///
  /// In en, this message translates to:
  /// **'From Bank Account'**
  String get fromBankAccount;

  /// No description provided for @toBankAccount.
  ///
  /// In en, this message translates to:
  /// **'To Bank Account'**
  String get toBankAccount;

  /// No description provided for @noteRefOptional.
  ///
  /// In en, this message translates to:
  /// **'Note / Ref (Optional)'**
  String get noteRefOptional;

  /// No description provided for @processingTransfer.
  ///
  /// In en, this message translates to:
  /// **'Processing Transfer...'**
  String get processingTransfer;

  /// No description provided for @completeTransfer.
  ///
  /// In en, this message translates to:
  /// **'Complete Transfer'**
  String get completeTransfer;

  /// No description provided for @rent.
  ///
  /// In en, this message translates to:
  /// **'Rent'**
  String get rent;

  /// No description provided for @maintenance.
  ///
  /// In en, this message translates to:
  /// **'Maintenance'**
  String get maintenance;

  /// No description provided for @foodRefreshment.
  ///
  /// In en, this message translates to:
  /// **'Food / Refreshment'**
  String get foodRefreshment;

  /// No description provided for @other.
  ///
  /// In en, this message translates to:
  /// **'Other'**
  String get other;

  /// No description provided for @enterValidAmountGreaterThanZero.
  ///
  /// In en, this message translates to:
  /// **'Please enter a valid amount greater than 0'**
  String get enterValidAmountGreaterThanZero;

  /// No description provided for @enterBankName.
  ///
  /// In en, this message translates to:
  /// **'Please enter bank name'**
  String get enterBankName;

  /// No description provided for @selectBankAccountOrEnterBankName.
  ///
  /// In en, this message translates to:
  /// **'Please select a bank account or enter bank name'**
  String get selectBankAccountOrEnterBankName;

  /// No description provided for @pleaseSelectCustomer.
  ///
  /// In en, this message translates to:
  /// **'Please select a customer'**
  String get pleaseSelectCustomer;

  /// No description provided for @pleaseSelectInvestor.
  ///
  /// In en, this message translates to:
  /// **'Please select an investor'**
  String get pleaseSelectInvestor;

  /// No description provided for @pleaseSelectSupplier.
  ///
  /// In en, this message translates to:
  /// **'Please select a supplier'**
  String get pleaseSelectSupplier;

  /// No description provided for @cashInReceived.
  ///
  /// In en, this message translates to:
  /// **'Cash In (Received)'**
  String get cashInReceived;

  /// No description provided for @cashOutPayment.
  ///
  /// In en, this message translates to:
  /// **'Cash Out (Payment)'**
  String get cashOutPayment;

  /// No description provided for @recordMoneyReceivedDesc.
  ///
  /// In en, this message translates to:
  /// **'Record money received into cash or bank'**
  String get recordMoneyReceivedDesc;

  /// No description provided for @recordPaymentGivenDesc.
  ///
  /// In en, this message translates to:
  /// **'Record payment given to supplier, expense, or investor'**
  String get recordPaymentGivenDesc;

  /// No description provided for @amountReceivedUpper.
  ///
  /// In en, this message translates to:
  /// **'AMOUNT RECEIVED'**
  String get amountReceivedUpper;

  /// No description provided for @amountPaidUpper.
  ///
  /// In en, this message translates to:
  /// **'AMOUNT PAID'**
  String get amountPaidUpper;

  /// No description provided for @amountIsRequired.
  ///
  /// In en, this message translates to:
  /// **'Amount is required'**
  String get amountIsRequired;

  /// No description provided for @ownDirect.
  ///
  /// In en, this message translates to:
  /// **'Own / Direct'**
  String get ownDirect;

  /// No description provided for @investorReturn.
  ///
  /// In en, this message translates to:
  /// **'Investor (Return)'**
  String get investorReturn;

  /// No description provided for @directOut.
  ///
  /// In en, this message translates to:
  /// **'Direct Out'**
  String get directOut;

  /// No description provided for @selectCategoryType.
  ///
  /// In en, this message translates to:
  /// **'Select Category / Type'**
  String get selectCategoryType;

  /// No description provided for @byNamePhone.
  ///
  /// In en, this message translates to:
  /// **'by name, phone...'**
  String get byNamePhone;

  /// No description provided for @noMatchingFound.
  ///
  /// In en, this message translates to:
  /// **'No matching {type} found'**
  String noMatchingFound(Object type);

  /// No description provided for @due.
  ///
  /// In en, this message translates to:
  /// **'Due'**
  String get due;

  /// No description provided for @advanceShort.
  ///
  /// In en, this message translates to:
  /// **'Adv'**
  String get advanceShort;

  /// No description provided for @payableColon.
  ///
  /// In en, this message translates to:
  /// **'Payable:'**
  String get payableColon;

  /// No description provided for @noCustomersFoundAddParty.
  ///
  /// In en, this message translates to:
  /// **'No customers found. Add customers in Party Ledger.'**
  String get noCustomersFoundAddParty;

  /// No description provided for @tapToSearchSelectCustomer.
  ///
  /// In en, this message translates to:
  /// **'Tap to search & select customer'**
  String get tapToSearchSelectCustomer;

  /// No description provided for @receivableFrom.
  ///
  /// In en, this message translates to:
  /// **'Receivable from'**
  String get receivableFrom;

  /// No description provided for @advanceWith.
  ///
  /// In en, this message translates to:
  /// **'Advance with'**
  String get advanceWith;

  /// No description provided for @customerBalanceIsSettled.
  ///
  /// In en, this message translates to:
  /// **'Customer balance is settled.'**
  String get customerBalanceIsSettled;

  /// No description provided for @noSuppliersFoundAddParty.
  ///
  /// In en, this message translates to:
  /// **'No suppliers found. Add suppliers in Party Ledger.'**
  String get noSuppliersFoundAddParty;

  /// No description provided for @tapToSearchSelectSupplier.
  ///
  /// In en, this message translates to:
  /// **'Tap to search & select supplier'**
  String get tapToSearchSelectSupplier;

  /// No description provided for @payableTo.
  ///
  /// In en, this message translates to:
  /// **'Payable to'**
  String get payableTo;

  /// No description provided for @advanceTo.
  ///
  /// In en, this message translates to:
  /// **'Advance to'**
  String get advanceTo;

  /// No description provided for @supplierBalanceIsSettled.
  ///
  /// In en, this message translates to:
  /// **'Supplier balance is settled.'**
  String get supplierBalanceIsSettled;

  /// No description provided for @noInvestorsFoundAddFirst.
  ///
  /// In en, this message translates to:
  /// **'No investors found. Add investors from the Investors screen.'**
  String get noInvestorsFoundAddFirst;

  /// No description provided for @tapToSearchSelectInvestor.
  ///
  /// In en, this message translates to:
  /// **'Tap to search & select investor'**
  String get tapToSearchSelectInvestor;

  /// No description provided for @investorBalanceColon.
  ///
  /// In en, this message translates to:
  /// **'Investor Balance:'**
  String get investorBalanceColon;

  /// No description provided for @expenseTitle.
  ///
  /// In en, this message translates to:
  /// **'Expense Title'**
  String get expenseTitle;

  /// No description provided for @expenseTitleExample.
  ///
  /// In en, this message translates to:
  /// **'e.g. Fuel, Lunch, Rent'**
  String get expenseTitleExample;

  /// No description provided for @titleRequired.
  ///
  /// In en, this message translates to:
  /// **'Title required'**
  String get titleRequired;

  /// No description provided for @paymentDestinationColon.
  ///
  /// In en, this message translates to:
  /// **'Payment Destination:'**
  String get paymentDestinationColon;

  /// No description provided for @paymentAccountColon.
  ///
  /// In en, this message translates to:
  /// **'Payment Account:'**
  String get paymentAccountColon;

  /// No description provided for @manualCustomBankEntry.
  ///
  /// In en, this message translates to:
  /// **'Manual / Custom Bank Entry'**
  String get manualCustomBankEntry;

  /// No description provided for @bankNameExample.
  ///
  /// In en, this message translates to:
  /// **'e.g. Meezan, HBL'**
  String get bankNameExample;

  /// No description provided for @accountNoExample.
  ///
  /// In en, this message translates to:
  /// **'e.g. 0102030405'**
  String get accountNoExample;

  /// No description provided for @saveCashIn.
  ///
  /// In en, this message translates to:
  /// **'Save Cash In'**
  String get saveCashIn;

  /// No description provided for @saveCashOut.
  ///
  /// In en, this message translates to:
  /// **'Save Cash Out'**
  String get saveCashOut;

  /// No description provided for @unnamed.
  ///
  /// In en, this message translates to:
  /// **'Unnamed'**
  String get unnamed;

  /// No description provided for @selectCustomer.
  ///
  /// In en, this message translates to:
  /// **'Select Customer'**
  String get selectCustomer;

  /// No description provided for @selectSupplier.
  ///
  /// In en, this message translates to:
  /// **'Select Supplier'**
  String get selectSupplier;

  /// No description provided for @confirm.
  ///
  /// In en, this message translates to:
  /// **'Confirm'**
  String get confirm;

  /// No description provided for @enterPin.
  ///
  /// In en, this message translates to:
  /// **'Enter PIN'**
  String get enterPin;

  /// No description provided for @invalidPinTryAgain.
  ///
  /// In en, this message translates to:
  /// **'Invalid PIN. Please try again.'**
  String get invalidPinTryAgain;

  /// No description provided for @thisAccountHasRemainingBalance.
  ///
  /// In en, this message translates to:
  /// **'This bank account currently has a remaining balance of'**
  String get thisAccountHasRemainingBalance;

  /// No description provided for @transferFundsBeforeDeletingDesc.
  ///
  /// In en, this message translates to:
  /// **'Please transfer all funds to another bank account or Cash in Hand before deleting.'**
  String get transferFundsBeforeDeletingDesc;

  /// No description provided for @deleteBankAccount.
  ///
  /// In en, this message translates to:
  /// **'Delete Bank Account'**
  String get deleteBankAccount;

  /// No description provided for @no.
  ///
  /// In en, this message translates to:
  /// **'No'**
  String get no;

  /// No description provided for @yesDelete.
  ///
  /// In en, this message translates to:
  /// **'Yes, Delete'**
  String get yesDelete;

  /// No description provided for @deleteAccount.
  ///
  /// In en, this message translates to:
  /// **'Delete Account'**
  String get deleteAccount;

  /// No description provided for @accountDeletedSuccessfully.
  ///
  /// In en, this message translates to:
  /// **'Account deleted successfully.'**
  String get accountDeletedSuccessfully;

  /// No description provided for @addBankAccount.
  ///
  /// In en, this message translates to:
  /// **'Add Bank Account'**
  String get addBankAccount;

  /// No description provided for @editBankAccount.
  ///
  /// In en, this message translates to:
  /// **'Edit Bank Account'**
  String get editBankAccount;

  /// No description provided for @addAccount.
  ///
  /// In en, this message translates to:
  /// **'Add Account'**
  String get addAccount;

  /// No description provided for @editAccount.
  ///
  /// In en, this message translates to:
  /// **'Edit Account'**
  String get editAccount;

  /// No description provided for @acShort.
  ///
  /// In en, this message translates to:
  /// **'A/C'**
  String get acShort;

  /// No description provided for @daily.
  ///
  /// In en, this message translates to:
  /// **'Daily'**
  String get daily;

  /// No description provided for @weekly.
  ///
  /// In en, this message translates to:
  /// **'Weekly'**
  String get weekly;

  /// No description provided for @monthly.
  ///
  /// In en, this message translates to:
  /// **'Monthly'**
  String get monthly;

  /// No description provided for @yearly.
  ///
  /// In en, this message translates to:
  /// **'Yearly'**
  String get yearly;

  /// No description provided for @totalDeposits.
  ///
  /// In en, this message translates to:
  /// **'Total Deposits'**
  String get totalDeposits;

  /// No description provided for @totalWithdrawals.
  ///
  /// In en, this message translates to:
  /// **'Total Withdrawals'**
  String get totalWithdrawals;

  /// No description provided for @amountRs.
  ///
  /// In en, this message translates to:
  /// **'Amount (Rs)'**
  String get amountRs;

  /// No description provided for @descriptionOptional.
  ///
  /// In en, this message translates to:
  /// **'Description (Optional)'**
  String get descriptionOptional;

  /// No description provided for @transactions.
  ///
  /// In en, this message translates to:
  /// **'Transactions'**
  String get transactions;

  /// No description provided for @noTransactionsYet.
  ///
  /// In en, this message translates to:
  /// **'No transactions yet.'**
  String get noTransactionsYet;

  /// No description provided for @qarzaManagementSubtitle.
  ///
  /// In en, this message translates to:
  /// **'Track loans taken (payables) and loans given (receivables) separately with dates and balances'**
  String get qarzaManagementSubtitle;

  /// No description provided for @addQarzaPerson.
  ///
  /// In en, this message translates to:
  /// **'Add Person'**
  String get addQarzaPerson;

  /// No description provided for @addQarzaPersonParty.
  ///
  /// In en, this message translates to:
  /// **'Add Qarza Person / Party'**
  String get addQarzaPersonParty;

  /// No description provided for @addNewPerson.
  ///
  /// In en, this message translates to:
  /// **'Add New Person'**
  String get addNewPerson;

  /// No description provided for @personNameRequired.
  ///
  /// In en, this message translates to:
  /// **'Person Name *'**
  String get personNameRequired;

  /// No description provided for @addressCnicOptional.
  ///
  /// In en, this message translates to:
  /// **'Address / CNIC (Optional)'**
  String get addressCnicOptional;

  /// No description provided for @categoryDirectionColon.
  ///
  /// In en, this message translates to:
  /// **'Category / Direction:'**
  String get categoryDirectionColon;

  /// No description provided for @both.
  ///
  /// In en, this message translates to:
  /// **'Both'**
  String get both;

  /// No description provided for @qarzaDiyaGiven.
  ///
  /// In en, this message translates to:
  /// **'Given (Lent)'**
  String get qarzaDiyaGiven;

  /// No description provided for @qarzaLiyaTaken.
  ///
  /// In en, this message translates to:
  /// **'Taken (Borrowed)'**
  String get qarzaLiyaTaken;

  /// No description provided for @openingBalanceInitialEntryOptional.
  ///
  /// In en, this message translates to:
  /// **'Opening Balance / Initial Entry (Optional)'**
  String get openingBalanceInitialEntryOptional;

  /// No description provided for @initialAmountRs.
  ///
  /// In en, this message translates to:
  /// **'Initial Amount (Rs.)'**
  String get initialAmountRs;

  /// No description provided for @typeColon.
  ///
  /// In en, this message translates to:
  /// **'Type:'**
  String get typeColon;

  /// No description provided for @paymentModeColon.
  ///
  /// In en, this message translates to:
  /// **'Payment Mode:'**
  String get paymentModeColon;

  /// No description provided for @accountHash.
  ///
  /// In en, this message translates to:
  /// **'Account #'**
  String get accountHash;

  /// No description provided for @refChequeHash.
  ///
  /// In en, this message translates to:
  /// **'Ref / Cheque #'**
  String get refChequeHash;

  /// No description provided for @notesRemarksOptional.
  ///
  /// In en, this message translates to:
  /// **'Notes / Remarks (Optional)'**
  String get notesRemarksOptional;

  /// No description provided for @savePerson.
  ///
  /// In en, this message translates to:
  /// **'Save Person'**
  String get savePerson;

  /// No description provided for @pleaseEnterName.
  ///
  /// In en, this message translates to:
  /// **'Please enter a name'**
  String get pleaseEnterName;

  /// No description provided for @newEntryColon.
  ///
  /// In en, this message translates to:
  /// **'New Entry:'**
  String get newEntryColon;

  /// No description provided for @entryActionColon.
  ///
  /// In en, this message translates to:
  /// **'Entry Action:'**
  String get entryActionColon;

  /// No description provided for @giveLoan.
  ///
  /// In en, this message translates to:
  /// **'Give Loan (We Lent)'**
  String get giveLoan;

  /// No description provided for @returnReceived.
  ///
  /// In en, this message translates to:
  /// **'Return Received (Received Back)'**
  String get returnReceived;

  /// No description provided for @takeLoan.
  ///
  /// In en, this message translates to:
  /// **'Take Loan (We Borrowed)'**
  String get takeLoan;

  /// No description provided for @returnPaid.
  ///
  /// In en, this message translates to:
  /// **'Return Paid (Paid Back)'**
  String get returnPaid;

  /// No description provided for @amountRsRequired.
  ///
  /// In en, this message translates to:
  /// **'Amount (Rs.) *'**
  String get amountRsRequired;

  /// No description provided for @saveEntry.
  ///
  /// In en, this message translates to:
  /// **'Save Entry'**
  String get saveEntry;

  /// No description provided for @qarzaDiyaGivenUpper.
  ///
  /// In en, this message translates to:
  /// **'QARZA DIYA (Given / Receivables)'**
  String get qarzaDiyaGivenUpper;

  /// No description provided for @remainingToReceiveBack.
  ///
  /// In en, this message translates to:
  /// **'Remaining to Receive Back'**
  String get remainingToReceiveBack;

  /// No description provided for @totalGiven.
  ///
  /// In en, this message translates to:
  /// **'Total Given'**
  String get totalGiven;

  /// No description provided for @qarzaLiyaTakenUpper.
  ///
  /// In en, this message translates to:
  /// **'QARZA LIYA (Taken / Payables)'**
  String get qarzaLiyaTakenUpper;

  /// No description provided for @remainingToPayBack.
  ///
  /// In en, this message translates to:
  /// **'Remaining to Pay Back'**
  String get remainingToPayBack;

  /// No description provided for @totalTaken.
  ///
  /// In en, this message translates to:
  /// **'Total Taken'**
  String get totalTaken;

  /// No description provided for @repaid.
  ///
  /// In en, this message translates to:
  /// **'Repaid'**
  String get repaid;

  /// No description provided for @searchByNameOrPhone.
  ///
  /// In en, this message translates to:
  /// **'Search by name or phone...'**
  String get searchByNameOrPhone;

  /// No description provided for @allPersons.
  ///
  /// In en, this message translates to:
  /// **'All Persons'**
  String get allPersons;

  /// No description provided for @noQarzaPersonsFound.
  ///
  /// In en, this message translates to:
  /// **'No Qarza Persons Found'**
  String get noQarzaPersonsFound;

  /// No description provided for @clickAddPersonToStartTracking.
  ///
  /// In en, this message translates to:
  /// **'Click \"Add Person\" to start tracking loans given and taken.'**
  String get clickAddPersonToStartTracking;

  /// No description provided for @receivableColon.
  ///
  /// In en, this message translates to:
  /// **'Receivable:'**
  String get receivableColon;

  /// No description provided for @entry.
  ///
  /// In en, this message translates to:
  /// **'Entry'**
  String get entry;

  /// No description provided for @pdfStatement.
  ///
  /// In en, this message translates to:
  /// **'PDF Statement'**
  String get pdfStatement;

  /// No description provided for @editPerson.
  ///
  /// In en, this message translates to:
  /// **'Edit Person'**
  String get editPerson;

  /// No description provided for @deletePersonTitle.
  ///
  /// In en, this message translates to:
  /// **'Delete Person'**
  String get deletePersonTitle;

  /// No description provided for @giveLoanBtn.
  ///
  /// In en, this message translates to:
  /// **'+ Give Loan'**
  String get giveLoanBtn;

  /// No description provided for @returnReceivedBtn.
  ///
  /// In en, this message translates to:
  /// **'📥 Return Received'**
  String get returnReceivedBtn;

  /// No description provided for @takeLoanBtn.
  ///
  /// In en, this message translates to:
  /// **'+ Take Loan'**
  String get takeLoanBtn;

  /// No description provided for @repayReturnBtn.
  ///
  /// In en, this message translates to:
  /// **'↩ Repay / Return'**
  String get repayReturnBtn;

  /// No description provided for @receivableGivenUpper.
  ///
  /// In en, this message translates to:
  /// **'RECEIVABLE (Given)'**
  String get receivableGivenUpper;

  /// No description provided for @givenColon.
  ///
  /// In en, this message translates to:
  /// **'Given:'**
  String get givenColon;

  /// No description provided for @returnColon.
  ///
  /// In en, this message translates to:
  /// **'Return:'**
  String get returnColon;

  /// No description provided for @payableTakenUpper.
  ///
  /// In en, this message translates to:
  /// **'PAYABLE (Taken)'**
  String get payableTakenUpper;

  /// No description provided for @takenColon.
  ///
  /// In en, this message translates to:
  /// **'Taken:'**
  String get takenColon;

  /// No description provided for @repaidColon.
  ///
  /// In en, this message translates to:
  /// **'Repaid:'**
  String get repaidColon;

  /// No description provided for @dateFilterColon.
  ///
  /// In en, this message translates to:
  /// **'Date Filter:'**
  String get dateFilterColon;

  /// No description provided for @allDates.
  ///
  /// In en, this message translates to:
  /// **'All Dates'**
  String get allDates;

  /// No description provided for @noTransactionsRecorded.
  ///
  /// In en, this message translates to:
  /// **'No Transactions Recorded'**
  String get noTransactionsRecorded;

  /// No description provided for @useButtonsAboveToRecordEntry.
  ///
  /// In en, this message translates to:
  /// **'Use the buttons above to record a loan or return entry.'**
  String get useButtonsAboveToRecordEntry;

  /// No description provided for @transactionHistoryLedger.
  ///
  /// In en, this message translates to:
  /// **'Transaction History / Ledger'**
  String get transactionHistoryLedger;

  /// No description provided for @loanGiven.
  ///
  /// In en, this message translates to:
  /// **'Loan Given'**
  String get loanGiven;

  /// No description provided for @returnReceivedTag.
  ///
  /// In en, this message translates to:
  /// **'Return Received'**
  String get returnReceivedTag;

  /// No description provided for @loanTaken.
  ///
  /// In en, this message translates to:
  /// **'Loan Taken'**
  String get loanTaken;

  /// No description provided for @returnPaidTag.
  ///
  /// In en, this message translates to:
  /// **'Return Paid'**
  String get returnPaidTag;

  /// No description provided for @refColon.
  ///
  /// In en, this message translates to:
  /// **'Ref:'**
  String get refColon;

  /// No description provided for @editPersonDetails.
  ///
  /// In en, this message translates to:
  /// **'Edit Person Details'**
  String get editPersonDetails;

  /// No description provided for @deletePersonQuestion.
  ///
  /// In en, this message translates to:
  /// **'Delete Person?'**
  String get deletePersonQuestion;

  /// No description provided for @deletePersonConfirmMsg.
  ///
  /// In en, this message translates to:
  /// **'Are you sure you want to delete this person and all associated transaction records?'**
  String get deletePersonConfirmMsg;

  /// No description provided for @deleteEntryQuestion.
  ///
  /// In en, this message translates to:
  /// **'Delete Entry?'**
  String get deleteEntryQuestion;

  /// No description provided for @deleteEntryConfirmMsg.
  ///
  /// In en, this message translates to:
  /// **'Are you sure you want to delete this transaction entry?'**
  String get deleteEntryConfirmMsg;

  /// No description provided for @given.
  ///
  /// In en, this message translates to:
  /// **'Given'**
  String get given;

  /// No description provided for @taken.
  ///
  /// In en, this message translates to:
  /// **'Taken'**
  String get taken;

  /// No description provided for @clear.
  ///
  /// In en, this message translates to:
  /// **'Clear'**
  String get clear;

  /// No description provided for @totalBuy.
  ///
  /// In en, this message translates to:
  /// **'Total Buy'**
  String get totalBuy;

  /// No description provided for @salesCount.
  ///
  /// In en, this message translates to:
  /// **'Sales Count'**
  String get salesCount;

  /// No description provided for @count.
  ///
  /// In en, this message translates to:
  /// **'Count'**
  String get count;

  /// No description provided for @profit.
  ///
  /// In en, this message translates to:
  /// **'Profit'**
  String get profit;

  /// No description provided for @from.
  ///
  /// In en, this message translates to:
  /// **'From'**
  String get from;

  /// No description provided for @to.
  ///
  /// In en, this message translates to:
  /// **'To'**
  String get to;

  /// No description provided for @fromDate.
  ///
  /// In en, this message translates to:
  /// **'From Date'**
  String get fromDate;

  /// No description provided for @toDate.
  ///
  /// In en, this message translates to:
  /// **'To Date'**
  String get toDate;

  /// No description provided for @directCustomer.
  ///
  /// In en, this message translates to:
  /// **'Direct Customer'**
  String get directCustomer;

  /// No description provided for @deleteDirectSale.
  ///
  /// In en, this message translates to:
  /// **'Delete Direct Sale'**
  String get deleteDirectSale;

  /// No description provided for @enterBusinessOrShippingAddress.
  ///
  /// In en, this message translates to:
  /// **'Enter business or shipping address'**
  String get enterBusinessOrShippingAddress;

  /// No description provided for @supplierAlreadyExists.
  ///
  /// In en, this message translates to:
  /// **'Supplier already exists'**
  String get supplierAlreadyExists;

  /// No description provided for @customerAlreadyExists.
  ///
  /// In en, this message translates to:
  /// **'Customer already exists'**
  String get customerAlreadyExists;

  /// No description provided for @piece.
  ///
  /// In en, this message translates to:
  /// **'Piece'**
  String get piece;

  /// No description provided for @kg.
  ///
  /// In en, this message translates to:
  /// **'KG'**
  String get kg;

  /// No description provided for @pleaseAddAtLeastOneProduct.
  ///
  /// In en, this message translates to:
  /// **'Please add at least one product'**
  String get pleaseAddAtLeastOneProduct;

  /// No description provided for @addAnotherProduct.
  ///
  /// In en, this message translates to:
  /// **'Add Another Product'**
  String get addAnotherProduct;

  /// No description provided for @addMoreProducts.
  ///
  /// In en, this message translates to:
  /// **'+ Add More Products'**
  String get addMoreProducts;

  /// No description provided for @totalItemsAndQuantityColon.
  ///
  /// In en, this message translates to:
  /// **'Total Items & Quantity:'**
  String get totalItemsAndQuantityColon;

  /// No description provided for @totalBuyAmountColon.
  ///
  /// In en, this message translates to:
  /// **'Total Buy Amount:'**
  String get totalBuyAmountColon;

  /// No description provided for @totalSaleAmountColon.
  ///
  /// In en, this message translates to:
  /// **'Total Sale Amount:'**
  String get totalSaleAmountColon;

  /// No description provided for @netProfitColon.
  ///
  /// In en, this message translates to:
  /// **'Net Profit:'**
  String get netProfitColon;

  /// No description provided for @paymentMode.
  ///
  /// In en, this message translates to:
  /// **'Payment Mode'**
  String get paymentMode;

  /// No description provided for @transactionRefChequeOptional.
  ///
  /// In en, this message translates to:
  /// **'Transaction Ref / Cheque # (Optional)'**
  String get transactionRefChequeOptional;

  /// No description provided for @noteDescriptionOptional.
  ///
  /// In en, this message translates to:
  /// **'Note / Description (Optional)'**
  String get noteDescriptionOptional;

  /// No description provided for @saveAll.
  ///
  /// In en, this message translates to:
  /// **'Save All'**
  String get saveAll;

  /// No description provided for @saveChanges.
  ///
  /// In en, this message translates to:
  /// **'Save Changes'**
  String get saveChanges;

  /// No description provided for @removeProduct.
  ///
  /// In en, this message translates to:
  /// **'Remove product'**
  String get removeProduct;

  /// No description provided for @buyColon.
  ///
  /// In en, this message translates to:
  /// **'Buy:'**
  String get buyColon;

  /// No description provided for @saleColon.
  ///
  /// In en, this message translates to:
  /// **'Sale:'**
  String get saleColon;

  /// No description provided for @profitColon.
  ///
  /// In en, this message translates to:
  /// **'Profit:'**
  String get profitColon;

  /// No description provided for @stockColon.
  ///
  /// In en, this message translates to:
  /// **'Stock:'**
  String get stockColon;

  /// No description provided for @select.
  ///
  /// In en, this message translates to:
  /// **'Select'**
  String get select;

  /// No description provided for @reservedSales.
  ///
  /// In en, this message translates to:
  /// **'Reserved Sales'**
  String get reservedSales;

  /// No description provided for @deleteReservedSale.
  ///
  /// In en, this message translates to:
  /// **'Delete Reserved Sale'**
  String get deleteReservedSale;

  /// No description provided for @deleteReservedSaleConfirmMsg.
  ///
  /// In en, this message translates to:
  /// **'Are you sure you want to delete this reserved sale?\n\nThis will restore reserved stock.'**
  String get deleteReservedSaleConfirmMsg;

  /// No description provided for @reservedSaleDeletedSuccessfully.
  ///
  /// In en, this message translates to:
  /// **'Reserved sale deleted successfully'**
  String get reservedSaleDeletedSuccessfully;

  /// No description provided for @releaseReservedItems.
  ///
  /// In en, this message translates to:
  /// **'Release Reserved Items'**
  String get releaseReservedItems;

  /// No description provided for @selectProductToReleaseFromStock.
  ///
  /// In en, this message translates to:
  /// **'Select a product to release from stock:'**
  String get selectProductToReleaseFromStock;

  /// No description provided for @release.
  ///
  /// In en, this message translates to:
  /// **'Release'**
  String get release;

  /// No description provided for @totalQty.
  ///
  /// In en, this message translates to:
  /// **'Total Qty'**
  String get totalQty;

  /// No description provided for @sourceSupplier.
  ///
  /// In en, this message translates to:
  /// **'Source Supplier'**
  String get sourceSupplier;

  /// No description provided for @defaultSupplier.
  ///
  /// In en, this message translates to:
  /// **'Default Supplier'**
  String get defaultSupplier;

  /// No description provided for @avail.
  ///
  /// In en, this message translates to:
  /// **'Avail'**
  String get avail;

  /// No description provided for @releaseQuantity.
  ///
  /// In en, this message translates to:
  /// **'Release Quantity'**
  String get releaseQuantity;

  /// No description provided for @max.
  ///
  /// In en, this message translates to:
  /// **'Max'**
  String get max;

  /// No description provided for @confirmRelease.
  ///
  /// In en, this message translates to:
  /// **'Confirm Release'**
  String get confirmRelease;

  /// No description provided for @itemReleasedSuccessfully.
  ///
  /// In en, this message translates to:
  /// **'Item released successfully'**
  String get itemReleasedSuccessfully;

  /// No description provided for @allReservedItemsReleasedForThisSale.
  ///
  /// In en, this message translates to:
  /// **'All reserved items released for this sale'**
  String get allReservedItemsReleasedForThisSale;

  /// No description provided for @viewCompleted.
  ///
  /// In en, this message translates to:
  /// **'View Completed'**
  String get viewCompleted;

  /// No description provided for @noReservedSalesFound.
  ///
  /// In en, this message translates to:
  /// **'No reserved sales found'**
  String get noReservedSalesFound;

  /// No description provided for @walkInCustomer.
  ///
  /// In en, this message translates to:
  /// **'Walk-in Customer'**
  String get walkInCustomer;

  /// No description provided for @reservedSalesDone.
  ///
  /// In en, this message translates to:
  /// **'Reserved Sales (Done)'**
  String get reservedSalesDone;

  /// No description provided for @completedReservedSales.
  ///
  /// In en, this message translates to:
  /// **'Completed Reserved Sales'**
  String get completedReservedSales;

  /// No description provided for @noCompletedReservedSalesFound.
  ///
  /// In en, this message translates to:
  /// **'No completed reserved sales found'**
  String get noCompletedReservedSalesFound;

  /// No description provided for @releasedColon.
  ///
  /// In en, this message translates to:
  /// **'Released:'**
  String get releasedColon;

  /// No description provided for @undoRelease.
  ///
  /// In en, this message translates to:
  /// **'Undo Release'**
  String get undoRelease;

  /// No description provided for @undoReleaseConfirmMsg.
  ///
  /// In en, this message translates to:
  /// **'Are you sure you want to undo this release? Stock will be reserved again and physical stock restored to the batch.'**
  String get undoReleaseConfirmMsg;

  /// No description provided for @undo.
  ///
  /// In en, this message translates to:
  /// **'Undo'**
  String get undo;

  /// No description provided for @releaseUndoneSuccessfully.
  ///
  /// In en, this message translates to:
  /// **'Release undone successfully'**
  String get releaseUndoneSuccessfully;

  /// No description provided for @invalidQuantity.
  ///
  /// In en, this message translates to:
  /// **'Invalid quantity'**
  String get invalidQuantity;

  /// No description provided for @notEnoughStockInBatch.
  ///
  /// In en, this message translates to:
  /// **'Not enough stock in selected batch'**
  String get notEnoughStockInBatch;

  /// No description provided for @autoFixBatchRemainingStock.
  ///
  /// In en, this message translates to:
  /// **'Auto-Fix Batch Remaining Stock'**
  String get autoFixBatchRemainingStock;

  /// No description provided for @batchStockReconciledSuccessfully.
  ///
  /// In en, this message translates to:
  /// **'Batch stock reconciled successfully!'**
  String get batchStockReconciledSuccessfully;

  /// No description provided for @shareInvoicePdf.
  ///
  /// In en, this message translates to:
  /// **'Share Invoice PDF'**
  String get shareInvoicePdf;

  /// No description provided for @whatsAppTextSummary.
  ///
  /// In en, this message translates to:
  /// **'WhatsApp Text Summary'**
  String get whatsAppTextSummary;

  /// No description provided for @previousBalanceColon.
  ///
  /// In en, this message translates to:
  /// **'Previous Balance:'**
  String get previousBalanceColon;

  /// No description provided for @balanceLeftColon.
  ///
  /// In en, this message translates to:
  /// **'Balance Left:'**
  String get balanceLeftColon;

  /// No description provided for @againstBillNo.
  ///
  /// In en, this message translates to:
  /// **'Against Bill #'**
  String get againstBillNo;

  /// No description provided for @trackBatchesQuantitiesPurchases.
  ///
  /// In en, this message translates to:
  /// **'Track batches, quantities & purchases from'**
  String get trackBatchesQuantitiesPurchases;

  /// No description provided for @batchAndPurchaseSummary.
  ///
  /// In en, this message translates to:
  /// **'Batch & Purchase Summary'**
  String get batchAndPurchaseSummary;

  /// No description provided for @refresh.
  ///
  /// In en, this message translates to:
  /// **'Refresh'**
  String get refresh;

  /// No description provided for @printPdfReport.
  ///
  /// In en, this message translates to:
  /// **'Print PDF Report'**
  String get printPdfReport;

  /// No description provided for @sharePdfReport.
  ///
  /// In en, this message translates to:
  /// **'Share PDF Report'**
  String get sharePdfReport;

  /// No description provided for @totalBatchesContainers.
  ///
  /// In en, this message translates to:
  /// **'Total Batches / Containers'**
  String get totalBatchesContainers;

  /// No description provided for @batches.
  ///
  /// In en, this message translates to:
  /// **'Batches'**
  String get batches;

  /// No description provided for @totalQuantityBought.
  ///
  /// In en, this message translates to:
  /// **'Total Quantity Bought'**
  String get totalQuantityBought;

  /// No description provided for @totalPurchaseAmount.
  ///
  /// In en, this message translates to:
  /// **'Total Purchase Amount'**
  String get totalPurchaseAmount;

  /// No description provided for @uniqueProducts.
  ///
  /// In en, this message translates to:
  /// **'Unique Products'**
  String get uniqueProducts;

  /// No description provided for @searchByProductNameOrBatchContainer.
  ///
  /// In en, this message translates to:
  /// **'Search by product name or batch/container...'**
  String get searchByProductNameOrBatchContainer;

  /// No description provided for @supplierCaps.
  ///
  /// In en, this message translates to:
  /// **'SUPPLIER'**
  String get supplierCaps;

  /// No description provided for @containerBatchCaps.
  ///
  /// In en, this message translates to:
  /// **'CONTAINER / BATCH'**
  String get containerBatchCaps;

  /// No description provided for @productNameCaps.
  ///
  /// In en, this message translates to:
  /// **'PRODUCT NAME'**
  String get productNameCaps;

  /// No description provided for @totalPriceCaps.
  ///
  /// In en, this message translates to:
  /// **'TOTAL PRICE'**
  String get totalPriceCaps;

  /// No description provided for @staffMember.
  ///
  /// In en, this message translates to:
  /// **'Staff member'**
  String get staffMember;

  /// No description provided for @addedSuccessfully.
  ///
  /// In en, this message translates to:
  /// **'added successfully!'**
  String get addedSuccessfully;

  /// No description provided for @errorUserHasNoValidCloudUuid.
  ///
  /// In en, this message translates to:
  /// **'Error: User has no valid cloud UUID.'**
  String get errorUserHasNoValidCloudUuid;

  /// No description provided for @failedToUpdatePassword.
  ///
  /// In en, this message translates to:
  /// **'Failed to update password'**
  String get failedToUpdatePassword;

  /// No description provided for @newSecretCode.
  ///
  /// In en, this message translates to:
  /// **'New Secret Code'**
  String get newSecretCode;

  /// No description provided for @confirmSecretCode.
  ///
  /// In en, this message translates to:
  /// **'Confirm Secret Code'**
  String get confirmSecretCode;

  /// No description provided for @saveSecretCode.
  ///
  /// In en, this message translates to:
  /// **'Save Secret Code'**
  String get saveSecretCode;

  /// No description provided for @deletedSuccessfully.
  ///
  /// In en, this message translates to:
  /// **'deleted successfully'**
  String get deletedSuccessfully;

  /// No description provided for @changeLoginPassword.
  ///
  /// In en, this message translates to:
  /// **'Change Login Password'**
  String get changeLoginPassword;

  /// No description provided for @setChangeSecretCode.
  ///
  /// In en, this message translates to:
  /// **'Set / Change Secret Code'**
  String get setChangeSecretCode;

  /// No description provided for @unblockUser.
  ///
  /// In en, this message translates to:
  /// **'Unblock User'**
  String get unblockUser;

  /// No description provided for @blockUser.
  ///
  /// In en, this message translates to:
  /// **'Block User'**
  String get blockUser;

  /// No description provided for @branch.
  ///
  /// In en, this message translates to:
  /// **'Branch'**
  String get branch;

  /// No description provided for @myBusinesses.
  ///
  /// In en, this message translates to:
  /// **'My Businesses'**
  String get myBusinesses;

  /// No description provided for @userProfile.
  ///
  /// In en, this message translates to:
  /// **'User Profile'**
  String get userProfile;

  /// No description provided for @unnamedBusiness.
  ///
  /// In en, this message translates to:
  /// **'Unnamed Business'**
  String get unnamedBusiness;

  /// No description provided for @createdColon.
  ///
  /// In en, this message translates to:
  /// **'Created:'**
  String get createdColon;

  /// No description provided for @viewDetailsComingSoon.
  ///
  /// In en, this message translates to:
  /// **'View Details coming soon.'**
  String get viewDetailsComingSoon;

  /// No description provided for @personalSecretCodeForEditDelete.
  ///
  /// In en, this message translates to:
  /// **'Personal Secret Code (for Edit/Delete)'**
  String get personalSecretCodeForEditDelete;

  /// No description provided for @usedToAuthorizeEditDeleteProfit.
  ///
  /// In en, this message translates to:
  /// **'Used to authorize editing/deleting entries & viewing profit'**
  String get usedToAuthorizeEditDeleteProfit;

  /// No description provided for @profileUpdatedSuccessfully.
  ///
  /// In en, this message translates to:
  /// **'Profile updated successfully!'**
  String get profileUpdatedSuccessfully;

  /// No description provided for @urdu.
  ///
  /// In en, this message translates to:
  /// **'Urdu'**
  String get urdu;

  /// No description provided for @lastSyncColon.
  ///
  /// In en, this message translates to:
  /// **'Last sync:'**
  String get lastSyncColon;

  /// No description provided for @viewYourAccountDetailsSwitchDesc.
  ///
  /// In en, this message translates to:
  /// **'View your account details, switch between businesses, or manage multi-branch settings.'**
  String get viewYourAccountDetailsSwitchDesc;

  /// No description provided for @viewProfileAndBusinesses.
  ///
  /// In en, this message translates to:
  /// **'View Profile & Businesses'**
  String get viewProfileAndBusinesses;

  /// No description provided for @moreBusinessSettings.
  ///
  /// In en, this message translates to:
  /// **'More Business Settings (Invoice, Prefix, Logo...)'**
  String get moreBusinessSettings;

  /// No description provided for @manageCashiersSalesmenDesc.
  ///
  /// In en, this message translates to:
  /// **'Manage cashiers, salesmen, branch admins, and super admins with granular roles and device synchronization.'**
  String get manageCashiersSalesmenDesc;

  /// No description provided for @manageStaffAndRoles.
  ///
  /// In en, this message translates to:
  /// **'Manage Staff & Roles'**
  String get manageStaffAndRoles;

  /// No description provided for @simpleSalesModeTitle.
  ///
  /// In en, this message translates to:
  /// **'Simple Sales Mode (Skip Customer Selection)'**
  String get simpleSalesModeTitle;

  /// No description provided for @simpleSalesModeDesc.
  ///
  /// In en, this message translates to:
  /// **'When enabled, direct sales will automatically select Walk-in Customer and go straight to checkout.'**
  String get simpleSalesModeDesc;

  /// No description provided for @showHideUnitOnInvoiceDesc.
  ///
  /// In en, this message translates to:
  /// **'Show or hide unit (e.g. Kg, Box, Pcs) on printed invoice items.'**
  String get showHideUnitOnInvoiceDesc;

  /// No description provided for @allowProductLevelDiscountsDesc.
  ///
  /// In en, this message translates to:
  /// **'Allow entering product-level discounts (percentage or fixed amount) during sales.'**
  String get allowProductLevelDiscountsDesc;

  /// No description provided for @hideToShowCurrentInvoiceOnlyDesc.
  ///
  /// In en, this message translates to:
  /// **'Hide to show only Current Invoice Total, Received, & Balance.'**
  String get hideToShowCurrentInvoiceOnlyDesc;

  /// No description provided for @showHideSalesmanOnInvoiceDesc.
  ///
  /// In en, this message translates to:
  /// **'Show or hide Salesman section/name from printed invoices.'**
  String get showHideSalesmanOnInvoiceDesc;

  /// No description provided for @requireSecretPassProfitDesc.
  ///
  /// In en, this message translates to:
  /// **'Require a secret password to view/reveal Profit on the Dashboard (shows **** by default).'**
  String get requireSecretPassProfitDesc;

  /// No description provided for @enableDisableInvestorsDesc.
  ///
  /// In en, this message translates to:
  /// **'Enable or disable Investors screen and investment tracking.'**
  String get enableDisableInvestorsDesc;

  /// No description provided for @enableDisableQarzaDesc.
  ///
  /// In en, this message translates to:
  /// **'Enable or disable Qarza (Loans Given / Taken) screen and tracking.'**
  String get enableDisableQarzaDesc;

  /// No description provided for @enableDisableDirectSalesDesc.
  ///
  /// In en, this message translates to:
  /// **'Enable or disable Direct Sales screen and direct sales tracking.'**
  String get enableDisableDirectSalesDesc;

  /// No description provided for @enableRoleRestrictionsDesc.
  ///
  /// In en, this message translates to:
  /// **'Enable role restrictions (e.g., restrict salesman from deleting entries) and show Staff Management.'**
  String get enableRoleRestrictionsDesc;

  /// No description provided for @allowZeroOutStockDesc.
  ///
  /// In en, this message translates to:
  /// **'Allow zeroing out or adjusting product stock with audit trail (Secret Password Protected).'**
  String get allowZeroOutStockDesc;

  /// No description provided for @setChangePersonalSecretCode.
  ///
  /// In en, this message translates to:
  /// **'Set / Change Personal Secret Code'**
  String get setChangePersonalSecretCode;

  /// No description provided for @changePersonalSecretCode.
  ///
  /// In en, this message translates to:
  /// **'Change Personal Secret Code'**
  String get changePersonalSecretCode;

  /// No description provided for @setPersonalSecretCode.
  ///
  /// In en, this message translates to:
  /// **'Set Personal Secret Code'**
  String get setPersonalSecretCode;

  /// No description provided for @personalSecretCodeUsageNotice.
  ///
  /// In en, this message translates to:
  /// **'This personal secret code is used to authorize sensitive actions such as editing/deleting transactions, viewing profit, and product buy prices.'**
  String get personalSecretCodeUsageNotice;

  /// No description provided for @currentSecretCode.
  ///
  /// In en, this message translates to:
  /// **'Current Secret Code'**
  String get currentSecretCode;

  /// No description provided for @confirmNewSecretCode.
  ///
  /// In en, this message translates to:
  /// **'Confirm New Secret Code'**
  String get confirmNewSecretCode;

  /// No description provided for @incorrectCurrentSecretCode.
  ///
  /// In en, this message translates to:
  /// **'Incorrect current secret code'**
  String get incorrectCurrentSecretCode;

  /// No description provided for @secretCodeCannotBeEmpty.
  ///
  /// In en, this message translates to:
  /// **'Secret code cannot be empty'**
  String get secretCodeCannotBeEmpty;

  /// No description provided for @newSecretCodesDoNotMatch.
  ///
  /// In en, this message translates to:
  /// **'New secret codes do not match'**
  String get newSecretCodesDoNotMatch;

  /// No description provided for @secretCodeUpdatedSuccessfully.
  ///
  /// In en, this message translates to:
  /// **'Personal secret code updated successfully!'**
  String get secretCodeUpdatedSuccessfully;

  /// No description provided for @currentPassword.
  ///
  /// In en, this message translates to:
  /// **'Current Password'**
  String get currentPassword;

  /// No description provided for @confirmNewPassword.
  ///
  /// In en, this message translates to:
  /// **'Confirm New Password'**
  String get confirmNewPassword;

  /// No description provided for @incorrectCurrentPassword.
  ///
  /// In en, this message translates to:
  /// **'Incorrect current password'**
  String get incorrectCurrentPassword;

  /// No description provided for @passwordCannotBeEmpty.
  ///
  /// In en, this message translates to:
  /// **'Password cannot be empty'**
  String get passwordCannotBeEmpty;

  /// No description provided for @passwordsDoNotMatch.
  ///
  /// In en, this message translates to:
  /// **'Passwords do not match'**
  String get passwordsDoNotMatch;

  /// No description provided for @passwordUpdatedSuccessfully.
  ///
  /// In en, this message translates to:
  /// **'Password updated successfully'**
  String get passwordUpdatedSuccessfully;

  /// No description provided for @businessNameCannotBeEmpty.
  ///
  /// In en, this message translates to:
  /// **'Business name cannot be empty'**
  String get businessNameCannotBeEmpty;

  /// No description provided for @businessInformationSaved.
  ///
  /// In en, this message translates to:
  /// **'Business information saved'**
  String get businessInformationSaved;

  /// No description provided for @backupAndSyncNow.
  ///
  /// In en, this message translates to:
  /// **'Backup & Sync Now'**
  String get backupAndSyncNow;

  /// No description provided for @downloadDataFromCloud.
  ///
  /// In en, this message translates to:
  /// **'Download Data from Cloud'**
  String get downloadDataFromCloud;

  /// No description provided for @downloading.
  ///
  /// In en, this message translates to:
  /// **'Downloading...'**
  String get downloading;

  /// No description provided for @forceResyncNotice.
  ///
  /// In en, this message translates to:
  /// **'This will mark all local records as \"unsynced\" and attempt to upload everything to the cloud again. Use this if you cleared your cloud database.'**
  String get forceResyncNotice;

  /// No description provided for @allRecordsMarkedAsUnsynced.
  ///
  /// In en, this message translates to:
  /// **'All records marked as unsynced. Click \"Backup & Sync Now\" to upload.'**
  String get allRecordsMarkedAsUnsynced;

  /// No description provided for @synchronizationCompletedSuccessfully.
  ///
  /// In en, this message translates to:
  /// **'Synchronization completed successfully'**
  String get synchronizationCompletedSuccessfully;

  /// No description provided for @syncFailedNotice.
  ///
  /// In en, this message translates to:
  /// **'Sync failed: Check your internet connection or cloud credentials'**
  String get syncFailedNotice;

  /// No description provided for @dataDownloadedSuccessfully.
  ///
  /// In en, this message translates to:
  /// **'Data downloaded successfully'**
  String get dataDownloadedSuccessfully;

  /// No description provided for @downloadFailedNotice.
  ///
  /// In en, this message translates to:
  /// **'Download failed: Check your internet connection or cloud credentials'**
  String get downloadFailedNotice;

  /// No description provided for @recordsSynced.
  ///
  /// In en, this message translates to:
  /// **'records synced'**
  String get recordsSynced;

  /// No description provided for @starting.
  ///
  /// In en, this message translates to:
  /// **'Starting...'**
  String get starting;

  /// No description provided for @calculatingPartyBalances.
  ///
  /// In en, this message translates to:
  /// **'Calculating party balances...'**
  String get calculatingPartyBalances;

  /// No description provided for @reconcilingStock.
  ///
  /// In en, this message translates to:
  /// **'Reconciling stock...'**
  String get reconcilingStock;

  /// No description provided for @downloadComplete.
  ///
  /// In en, this message translates to:
  /// **'Download complete!'**
  String get downloadComplete;

  /// No description provided for @warning.
  ///
  /// In en, this message translates to:
  /// **'Warning!'**
  String get warning;

  /// No description provided for @deleteBusinessConfirmMsg.
  ///
  /// In en, this message translates to:
  /// **'Are you sure you want to delete this business? All data related to this business will be hidden. This action cannot be undone.'**
  String get deleteBusinessConfirmMsg;

  /// No description provided for @enterSecretPasswordToConfirm.
  ///
  /// In en, this message translates to:
  /// **'Enter Secret Password to Confirm'**
  String get enterSecretPasswordToConfirm;

  /// No description provided for @incorrectSecretPassword.
  ///
  /// In en, this message translates to:
  /// **'Incorrect secret password!'**
  String get incorrectSecretPassword;

  /// No description provided for @businessDeletedSuccessfully.
  ///
  /// In en, this message translates to:
  /// **'Business deleted successfully!'**
  String get businessDeletedSuccessfully;

  /// No description provided for @fieldNameBrand.
  ///
  /// In en, this message translates to:
  /// **'Field Name (e.g. Brand)'**
  String get fieldNameBrand;

  /// No description provided for @fieldType.
  ///
  /// In en, this message translates to:
  /// **'Field Type'**
  String get fieldType;

  /// No description provided for @contactNumber.
  ///
  /// In en, this message translates to:
  /// **'Contact Number'**
  String get contactNumber;

  /// No description provided for @businessAddress.
  ///
  /// In en, this message translates to:
  /// **'Business Address'**
  String get businessAddress;

  /// No description provided for @businessDefaultSecretCodeFallback.
  ///
  /// In en, this message translates to:
  /// **'Business Default Secret Code (Fallback)'**
  String get businessDefaultSecretCodeFallback;

  /// No description provided for @fallbackCodeIfSuperAdminNotSet.
  ///
  /// In en, this message translates to:
  /// **'Fallback code if a Super Admin or user has not set their personal code'**
  String get fallbackCodeIfSuperAdminNotSet;

  /// No description provided for @invoicePrefixEg.
  ///
  /// In en, this message translates to:
  /// **'Invoice Prefix (e.g. INV-)'**
  String get invoicePrefixEg;

  /// No description provided for @invoiceFooterMessage.
  ///
  /// In en, this message translates to:
  /// **'Invoice Footer Message'**
  String get invoiceFooterMessage;

  /// No description provided for @salesmenOrderBookersCommaSeparated.
  ///
  /// In en, this message translates to:
  /// **'Salesmen / Order Bookers (Comma Separated, e.g. Ali Khan, Faheem K, Usman)'**
  String get salesmenOrderBookersCommaSeparated;

  /// No description provided for @enterNamesOfSalesmenSeparatedByCommas.
  ///
  /// In en, this message translates to:
  /// **'Enter names of salesmen separated by commas. These will be selectable when creating new transactions.'**
  String get enterNamesOfSalesmenSeparatedByCommas;

  /// No description provided for @invoiceTemplate.
  ///
  /// In en, this message translates to:
  /// **'Invoice Template'**
  String get invoiceTemplate;

  /// No description provided for @najidFancyShowroom.
  ///
  /// In en, this message translates to:
  /// **'Najid Fancy Showroom'**
  String get najidFancyShowroom;

  /// No description provided for @khanbazTradersClassicGrid.
  ///
  /// In en, this message translates to:
  /// **'Khanbaz Traders (Classic Grid)'**
  String get khanbazTradersClassicGrid;

  /// No description provided for @hassanEnterprisesPharma.
  ///
  /// In en, this message translates to:
  /// **'Hassan Enterprises (Pharma Distributor)'**
  String get hassanEnterprisesPharma;

  /// No description provided for @masterAutoSaleInvoice.
  ///
  /// In en, this message translates to:
  /// **'Master Auto (Sale Invoice)'**
  String get masterAutoSaleInvoice;

  /// No description provided for @sufyanAndBrothers.
  ///
  /// In en, this message translates to:
  /// **'Sufyan and Brothers'**
  String get sufyanAndBrothers;

  /// No description provided for @salmanMobileBannu.
  ///
  /// In en, this message translates to:
  /// **'Salman Mobile (Bannu Sale & Purchase)'**
  String get salmanMobileBannu;

  /// No description provided for @previewNajidFancyShowroomTemplate.
  ///
  /// In en, this message translates to:
  /// **'Preview Najid Fancy Showroom Template'**
  String get previewNajidFancyShowroomTemplate;

  /// No description provided for @previewKhanbazTradersTemplate.
  ///
  /// In en, this message translates to:
  /// **'Preview Khanbaz Traders Template'**
  String get previewKhanbazTradersTemplate;

  /// No description provided for @previewHassanEnterprisesTemplate.
  ///
  /// In en, this message translates to:
  /// **'Preview Hassan Enterprises (Pharma) Template'**
  String get previewHassanEnterprisesTemplate;

  /// No description provided for @previewMasterAutoTemplate.
  ///
  /// In en, this message translates to:
  /// **'Preview Master Auto Template'**
  String get previewMasterAutoTemplate;

  /// No description provided for @previewSufyanAndBrothersTemplate.
  ///
  /// In en, this message translates to:
  /// **'Preview Sufyan and Brothers Template'**
  String get previewSufyanAndBrothersTemplate;

  /// No description provided for @previewSalmanMobileTemplate.
  ///
  /// In en, this message translates to:
  /// **'Preview Salman Mobile Template'**
  String get previewSalmanMobileTemplate;

  /// No description provided for @currencySymbol.
  ///
  /// In en, this message translates to:
  /// **'Currency Symbol'**
  String get currencySymbol;

  /// No description provided for @businessNatureClientSaleFields.
  ///
  /// In en, this message translates to:
  /// **'Business Nature & Client/Sale Fields'**
  String get businessNatureClientSaleFields;

  /// No description provided for @configureExtraClientDetailsDesc.
  ///
  /// In en, this message translates to:
  /// **'Configure extra client details (like Father Name, CNIC) or IMEI / Serial number tracking based on your business nature.'**
  String get configureExtraClientDetailsDesc;

  /// No description provided for @businessTypePreset.
  ///
  /// In en, this message translates to:
  /// **'Business Type Preset'**
  String get businessTypePreset;

  /// No description provided for @generalRetailGroceryStandard.
  ///
  /// In en, this message translates to:
  /// **'General Retail / Grocery (Standard Checkout)'**
  String get generalRetailGroceryStandard;

  /// No description provided for @mobileElectronicsImeiCnic.
  ///
  /// In en, this message translates to:
  /// **'Mobile & Electronics (IMEI + CNIC + Father Name)'**
  String get mobileElectronicsImeiCnic;

  /// No description provided for @customConfiguration.
  ///
  /// In en, this message translates to:
  /// **'Custom Configuration'**
  String get customConfiguration;

  /// No description provided for @askCustomerFatherName.
  ///
  /// In en, this message translates to:
  /// **'Ask Customer Father Name'**
  String get askCustomerFatherName;

  /// No description provided for @requiredForMobileSalesDesc.
  ///
  /// In en, this message translates to:
  /// **'Required for mobile sales, hire purchase / installments, and legal verification'**
  String get requiredForMobileSalesDesc;

  /// No description provided for @askCustomerCnicNationalId.
  ///
  /// In en, this message translates to:
  /// **'Ask Customer CNIC / National ID'**
  String get askCustomerCnicNationalId;

  /// No description provided for @recordNationalIdBuyerDesc.
  ///
  /// In en, this message translates to:
  /// **'Record National ID of buyer (anti-theft & police verification)'**
  String get recordNationalIdBuyerDesc;

  /// No description provided for @enableImeiSerialTrackingOnSales.
  ///
  /// In en, this message translates to:
  /// **'Enable IMEI / Serial Number Tracking on Sales'**
  String get enableImeiSerialTrackingOnSales;

  /// No description provided for @allowsEnteringScanningImeiDesc.
  ///
  /// In en, this message translates to:
  /// **'Allows entering or scanning IMEI/Serial number for each phone/device sold'**
  String get allowsEnteringScanningImeiDesc;

  /// No description provided for @printImeiCustomerDetailsOnReceipt.
  ///
  /// In en, this message translates to:
  /// **'Print IMEI & Customer Details on Receipt'**
  String get printImeiCustomerDetailsOnReceipt;

  /// No description provided for @displayImeiCnicFatherNameDesc.
  ///
  /// In en, this message translates to:
  /// **'Display IMEI number, CNIC, and Father Name on thermal & PDF invoices'**
  String get displayImeiCnicFatherNameDesc;

  /// No description provided for @deleteBusiness.
  ///
  /// In en, this message translates to:
  /// **'Delete Business'**
  String get deleteBusiness;

  /// No description provided for @saleInvoiceAttributes.
  ///
  /// In en, this message translates to:
  /// **'Sale Invoice Attributes'**
  String get saleInvoiceAttributes;

  /// No description provided for @saleInvoiceAttributesSubtitle.
  ///
  /// In en, this message translates to:
  /// **'Product attributes recorded only at sale time & saved on the invoice.'**
  String get saleInvoiceAttributesSubtitle;

  /// No description provided for @addSaleInvoiceAttribute.
  ///
  /// In en, this message translates to:
  /// **'Add Sale Invoice Attribute'**
  String get addSaleInvoiceAttribute;

  /// No description provided for @saleAttributeCaptureNotice.
  ///
  /// In en, this message translates to:
  /// **'This field will be captured during sale and saved only on the sale invoice (e.g. IMEI, Model, Engine No).'**
  String get saleAttributeCaptureNotice;

  /// No description provided for @attributeNameRequired.
  ///
  /// In en, this message translates to:
  /// **'Attribute Name *'**
  String get attributeNameRequired;

  /// No description provided for @attributeNameHint.
  ///
  /// In en, this message translates to:
  /// **'e.g. IMEI 1, Battery Health'**
  String get attributeNameHint;

  /// No description provided for @requiredOnCheckout.
  ///
  /// In en, this message translates to:
  /// **'Required on Checkout?'**
  String get requiredOnCheckout;

  /// No description provided for @addAttribute.
  ///
  /// In en, this message translates to:
  /// **'Add Attribute'**
  String get addAttribute;

  /// No description provided for @noSaleInvoiceAttributesDefined.
  ///
  /// In en, this message translates to:
  /// **'No Sale Invoice Attributes Defined'**
  String get noSaleInvoiceAttributesDefined;

  /// No description provided for @addFieldsLikeImeiDesc.
  ///
  /// In en, this message translates to:
  /// **'Add fields like IMEI, Phone Model, Warranty, Chassis No, or Color to capture them whenever an item is sold.'**
  String get addFieldsLikeImeiDesc;

  /// No description provided for @plusImeiNumber.
  ///
  /// In en, this message translates to:
  /// **'+ IMEI Number'**
  String get plusImeiNumber;

  /// No description provided for @plusPhoneModel.
  ///
  /// In en, this message translates to:
  /// **'+ Phone Model'**
  String get plusPhoneModel;

  /// No description provided for @plusWarrantyPeriod.
  ///
  /// In en, this message translates to:
  /// **'+ Warranty Period'**
  String get plusWarrantyPeriod;

  /// No description provided for @imeiNumber.
  ///
  /// In en, this message translates to:
  /// **'IMEI Number'**
  String get imeiNumber;

  /// No description provided for @phoneModel.
  ///
  /// In en, this message translates to:
  /// **'Phone Model'**
  String get phoneModel;

  /// No description provided for @warrantyPeriod.
  ///
  /// In en, this message translates to:
  /// **'Warranty Period'**
  String get warrantyPeriod;

  /// No description provided for @engineNo.
  ///
  /// In en, this message translates to:
  /// **'Engine No'**
  String get engineNo;

  /// No description provided for @chassisNo.
  ///
  /// In en, this message translates to:
  /// **'Chassis No'**
  String get chassisNo;

  /// No description provided for @colorVariant.
  ///
  /// In en, this message translates to:
  /// **'Color / Variant'**
  String get colorVariant;

  /// No description provided for @requiredOnSaleColon.
  ///
  /// In en, this message translates to:
  /// **'Required on sale:'**
  String get requiredOnSaleColon;

  /// No description provided for @requiredColon.
  ///
  /// In en, this message translates to:
  /// **'Required:'**
  String get requiredColon;

  /// No description provided for @deleteFieldTooltip.
  ///
  /// In en, this message translates to:
  /// **'Delete field'**
  String get deleteFieldTooltip;

  /// No description provided for @yes.
  ///
  /// In en, this message translates to:
  /// **'Yes'**
  String get yes;

  /// No description provided for @razaAndAhmadTraders.
  ///
  /// In en, this message translates to:
  /// **'Raza and Ahmad Traders'**
  String get razaAndAhmadTraders;

  /// No description provided for @previewRazaTemplate.
  ///
  /// In en, this message translates to:
  /// **'Preview Raza and Ahmad Template'**
  String get previewRazaTemplate;

  /// No description provided for @fromLabel.
  ///
  /// In en, this message translates to:
  /// **'FROM'**
  String get fromLabel;

  /// No description provided for @searchHint.
  ///
  /// In en, this message translates to:
  /// **'Search'**
  String get searchHint;

  /// No description provided for @phoneExampleHint.
  ///
  /// In en, this message translates to:
  /// **'e.g. 03101234567'**
  String get phoneExampleHint;

  /// No description provided for @withSaleAttributes.
  ///
  /// In en, this message translates to:
  /// **'With Sale Attributes'**
  String get withSaleAttributes;

  /// No description provided for @done.
  ///
  /// In en, this message translates to:
  /// **'Done'**
  String get done;

  /// No description provided for @pcsUnit.
  ///
  /// In en, this message translates to:
  /// **'PCS'**
  String get pcsUnit;

  /// No description provided for @noneOption.
  ///
  /// In en, this message translates to:
  /// **'NONE'**
  String get noneOption;

  /// No description provided for @dozen12.
  ///
  /// In en, this message translates to:
  /// **'Dozzen(12)'**
  String get dozen12;

  /// No description provided for @boxUnit.
  ///
  /// In en, this message translates to:
  /// **'Box'**
  String get boxUnit;

  /// No description provided for @packUnit.
  ///
  /// In en, this message translates to:
  /// **'Pack'**
  String get packUnit;

  /// No description provided for @gramUnit.
  ///
  /// In en, this message translates to:
  /// **'Gram'**
  String get gramUnit;

  /// No description provided for @bottleUnit.
  ///
  /// In en, this message translates to:
  /// **'Bottle'**
  String get bottleUnit;

  /// No description provided for @literUnit.
  ///
  /// In en, this message translates to:
  /// **'Liter'**
  String get literUnit;

  /// No description provided for @inchUnit.
  ///
  /// In en, this message translates to:
  /// **'Inch'**
  String get inchUnit;

  /// No description provided for @nameExampleHint.
  ///
  /// In en, this message translates to:
  /// **'e.g. Abdul Rehman'**
  String get nameExampleHint;

  /// No description provided for @cnicExampleHint.
  ///
  /// In en, this message translates to:
  /// **'e.g. 35202-1234567-1'**
  String get cnicExampleHint;

  /// No description provided for @amountExample5000.
  ///
  /// In en, this message translates to:
  /// **'e.g. 5000'**
  String get amountExample5000;

  /// No description provided for @passwordResetLinkSent.
  ///
  /// In en, this message translates to:
  /// **'Password reset link sent to your email.'**
  String get passwordResetLinkSent;

  /// No description provided for @cloudLogin.
  ///
  /// In en, this message translates to:
  /// **'Cloud Login'**
  String get cloudLogin;

  /// No description provided for @createAccount.
  ///
  /// In en, this message translates to:
  /// **'Create Account'**
  String get createAccount;

  /// No description provided for @setupLocalPin.
  ///
  /// In en, this message translates to:
  /// **'Setup Local PIN'**
  String get setupLocalPin;

  /// No description provided for @enterLocalPin.
  ///
  /// In en, this message translates to:
  /// **'Enter Local PIN'**
  String get enterLocalPin;

  /// No description provided for @welcome.
  ///
  /// In en, this message translates to:
  /// **'Welcome'**
  String get welcome;

  /// No description provided for @createBusiness.
  ///
  /// In en, this message translates to:
  /// **'Create Business'**
  String get createBusiness;

  /// No description provided for @restoreDatabase.
  ///
  /// In en, this message translates to:
  /// **'Restore Database'**
  String get restoreDatabase;

  /// No description provided for @loginWithCloudSubtitle.
  ///
  /// In en, this message translates to:
  /// **'Login with your cloud account to sync data'**
  String get loginWithCloudSubtitle;

  /// No description provided for @createCloudAccountSubtitle.
  ///
  /// In en, this message translates to:
  /// **'Create a new cloud account to backup your data'**
  String get createCloudAccountSubtitle;

  /// No description provided for @setupLocalPinSubtitle.
  ///
  /// In en, this message translates to:
  /// **'Create a local PIN for offline access to this device'**
  String get setupLocalPinSubtitle;

  /// No description provided for @enterLocalPinSubtitle.
  ///
  /// In en, this message translates to:
  /// **'Enter your offline PIN to access the app'**
  String get enterLocalPinSubtitle;

  /// No description provided for @restoreOrCreateSubtitle.
  ///
  /// In en, this message translates to:
  /// **'Would you like to restore an existing database or create a new one?'**
  String get restoreOrCreateSubtitle;

  /// No description provided for @initBusinessSubtitle.
  ///
  /// In en, this message translates to:
  /// **'Initialize a new business in the cloud'**
  String get initBusinessSubtitle;

  /// No description provided for @restoreDatabaseSubtitle.
  ///
  /// In en, this message translates to:
  /// **'Download your business data from the cloud'**
  String get restoreDatabaseSubtitle;

  /// No description provided for @enterNewPasswordSubtitle.
  ///
  /// In en, this message translates to:
  /// **'Enter your new password below'**
  String get enterNewPasswordSubtitle;

  /// No description provided for @login.
  ///
  /// In en, this message translates to:
  /// **'Login'**
  String get login;

  /// No description provided for @signUp.
  ///
  /// In en, this message translates to:
  /// **'Sign Up'**
  String get signUp;

  /// No description provided for @setPin.
  ///
  /// In en, this message translates to:
  /// **'Set PIN'**
  String get setPin;

  /// No description provided for @unlockApp.
  ///
  /// In en, this message translates to:
  /// **'Unlock App'**
  String get unlockApp;

  /// No description provided for @confirmAndCreate.
  ///
  /// In en, this message translates to:
  /// **'Confirm & Create'**
  String get confirmAndCreate;

  /// No description provided for @startRestore.
  ///
  /// In en, this message translates to:
  /// **'Start Restore'**
  String get startRestore;

  /// No description provided for @forgotPassword.
  ///
  /// In en, this message translates to:
  /// **'Forgot Password?'**
  String get forgotPassword;

  /// No description provided for @forgotPinSignInCloud.
  ///
  /// In en, this message translates to:
  /// **'Forgot PIN? Sign in with Cloud Account'**
  String get forgotPinSignInCloud;

  /// No description provided for @signInAnotherAccount.
  ///
  /// In en, this message translates to:
  /// **'Sign in with another account'**
  String get signInAnotherAccount;

  /// No description provided for @firstTimeSetupSuperAdmin.
  ///
  /// In en, this message translates to:
  /// **'First Time Setup? Create Super Admin Account'**
  String get firstTimeSetupSuperAdmin;

  /// No description provided for @alreadyHaveAccountLogin.
  ///
  /// In en, this message translates to:
  /// **'Already have an account? Login'**
  String get alreadyHaveAccountLogin;

  /// No description provided for @back.
  ///
  /// In en, this message translates to:
  /// **'Back'**
  String get back;

  /// No description provided for @payOrReceive.
  ///
  /// In en, this message translates to:
  /// **'Pay / Receive'**
  String get payOrReceive;

  /// No description provided for @payingToCustomer.
  ///
  /// In en, this message translates to:
  /// **'Giving money to customer'**
  String get payingToCustomer;

  /// No description provided for @receivingFromCustomer.
  ///
  /// In en, this message translates to:
  /// **'Receiving money from customer'**
  String get receivingFromCustomer;

  /// No description provided for @payingToSupplier.
  ///
  /// In en, this message translates to:
  /// **'Giving money to supplier'**
  String get payingToSupplier;

  /// No description provided for @receivingFromSupplier.
  ///
  /// In en, this message translates to:
  /// **'Receiving money from supplier'**
  String get receivingFromSupplier;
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
