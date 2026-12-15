import 'package:puzzle/data/purchase/plus_gateway.dart';

/// The F-Droid build has no store SDK. The recipe copies this file over
/// `lib/data/purchase/in_app_purchase_gateway.dart`, so the shared call sites
/// keep the same name and behave as a store that is not there.
class InAppPurchaseGateway extends UnavailablePlusGateway {
  InAppPurchaseGateway({Duration restoreSettle = const Duration(seconds: 2)});
}
