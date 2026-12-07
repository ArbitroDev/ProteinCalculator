import 'package:flutter/services.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:food_data/common_foods.dart';

/// The common foods, read once from [commonFoodsAsset].
final commonFoodsProvider = FutureProvider<List<CommonFood>>(
  (ref) async =>
      parseCommonFoods(await rootBundle.loadString(commonFoodsAsset)),
);
