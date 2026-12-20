# feature_template.md — feature-first skeleton (GetX)

Every feature = `data / domen/{binding,controllers} / models / presentation/{pages,widgets}`.
Copy this skeleton per feature. Example feature `<x>` (e.g. `home`, `profile`).

```
lib/features/<x>/
├── data/<x>_repository.dart
├── domen/
│   ├── binding/<x>_binding.dart
│   └── controllers/<x>_controller.dart
├── models/<x>_model.dart            # feature-local models (if any)
└── presentation/
    ├── pages/<x>_page.dart
    └── widgets/
```

## Binding — `domen/binding/<x>_binding.dart`
```dart
import 'package:get/get.dart';
import '../controllers/<x>_controller.dart';

class XBinding extends Bindings {
  @override
  void dependencies() {
    Get.lazyPut<XController>(() => XController());
    // Get.lazyPut(() => XRepository());  // if the controller needs it
  }
}
```

## Controller — `domen/controllers/<x>_controller.dart`
```dart
import 'package:get/get.dart';
import '../../data/<x>_repository.dart';

class XController extends GetxController {
  final _repo = XRepository();

  final isLoading = false.obs;
  final errorMessage = ''.obs;
  final items = <XModel>[].obs;

  @override
  void onInit() {
    super.onInit();
    load();
  }

  Future<void> load() async {
    try {
      isLoading.value = true;
      errorMessage.value = '';
      items.value = await _repo.fetch();
    } catch (e) {
      errorMessage.value = e.toString();   // ApiClient throws user-facing strings
    } finally {
      isLoading.value = false;
    }
  }

  Future<void> refreshAll() => load();   // wire to pull-to-refresh
}
```

## Repository — `data/<x>_repository.dart`
```dart
import '../../../core/network/api_client.dart';
import '../../../core/network/api_endpoints.dart';
import '../models/<x>_model.dart';

class XRepository {
  Future<List<XModel>> fetch() async {
    final resp = await ApiClient().get(ApiEndpoints.someEndpoint);
    final list = (resp is Map ? resp['data'] : resp) as List? ?? const [];
    return list.map((e) => XModel.fromJson(e as Map<String, dynamic>)).toList();
  }
}
```

## Page — `presentation/pages/<x>_page.dart`
```dart
import 'package:flutter/material.dart';
import 'package:flutter_screenutil/flutter_screenutil.dart';
import 'package:get/get.dart';
import '../../domen/controllers/<x>_controller.dart';

class XPage extends StatelessWidget {
  const XPage({super.key});

  @override
  Widget build(BuildContext context) {
    final c = Get.find<XController>();      // provided by XBinding, or Get.put here
    return Scaffold(
      appBar: AppBar(title: Text('x.title'.tr)),   // GetX translations
      body: RefreshIndicator(
        onRefresh: c.refreshAll,
        child: Obx(() {
          if (c.isLoading.value) return const Center(child: CircularProgressIndicator());
          if (c.errorMessage.isNotEmpty) return Center(child: Text(c.errorMessage.value));
          return ListView.builder(
            padding: EdgeInsets.all(16.w),
            itemCount: c.items.length,
            itemBuilder: (_, i) => /* a widget using .w/.h/.r/.sp */ const SizedBox(),
          );
        }),
      ),
    );
  }
}
```

## Model — `models/<x>_model.dart`
```dart
class XModel {
  final int id;
  final String name;
  final String? nameBn;
  const XModel({required this.id, required this.name, this.nameBn});

  factory XModel.fromJson(Map<String, dynamic> j) => XModel(
    id: j['id'] as int,
    name: j['name']?.toString() ?? '',
    nameBn: j['nameBn']?.toString(),
  );

  /// Bangla-first label with en fallback.
  String label(bool isBn) =>
      isBn && (nameBn != null && nameBn!.isNotEmpty) ? nameBn! : name;
}
```

## Routing
Navigate with the binding so the controller is provisioned lazily:
```dart
Get.to(() => const XPage(), binding: XBinding());
```
For tabs/root shells, `Get.put(XController(), permanent: true)` in the shell, or a
`GetMaterialApp.getPages` route list with `binding:` per page.

## Localization
Use GetX `Translations` (`LocalizationString` with a bn+en key map) and `'key'.tr`.
Default locale `bn`. Numbers localize to Bengali digits on display when the locale
is bn (keep a `toBanglaDigits` helper in utils).
