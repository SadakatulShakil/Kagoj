import 'package:flutter/material.dart';
import 'package:flutter_screenutil/flutter_screenutil.dart';
import 'package:get/get.dart';

import '../../../../core/responsive/responsive_layout.dart';
import '../../../../core/theme/app_fonts.dart';
import '../../../../core/theme/app_theme_colors.dart';
import '../../domen/controllers/ask_controller.dart';
import '../widgets/ask_bubble.dart';

/// Questions about the user's own papers: answered from the phone first,
/// "Ask AI" only when that fails and only when the user taps it.
class AskPage extends StatefulWidget {
  const AskPage({super.key});

  @override
  State<AskPage> createState() => _AskPageState();
}

class _AskPageState extends State<AskPage> {
  final _input = TextEditingController();
  final _focus = FocusNode();
  late final AskController c = Get.find<AskController>();

  @override
  void dispose() {
    _input.dispose();
    _focus.dispose();
    super.dispose();
  }

  Future<void> _send([String? text]) async {
    final q = (text ?? _input.text).trim();
    if (q.isEmpty) return;
    _input.clear();
    await c.ask(q);
  }

  @override
  Widget build(BuildContext context) {
    return Scaffold(
      appBar: AppBar(
        title: Text('ask.title'.tr),
        actions: [
          Obx(
            () => c.messages.isEmpty
                ? const SizedBox.shrink()
                : IconButton(
                    key: const Key('ask_clear'),
                    tooltip: 'ask.clear'.tr,
                    onPressed: c.clear,
                    icon: const Icon(Icons.delete_sweep_outlined),
                  ),
          ),
        ],
      ),
      body: MaxWidthBox(
        child: Column(
          children: [
            Expanded(
              child: Obx(() {
                // Read here so Obx tracks them (bubbles build later).
                c.busy.value;
                final msgs = c.messages.toList();
                if (msgs.isEmpty) return _Intro(onPick: _send);
                return ListView.builder(
                  key: const Key('ask_list'),
                  reverse: true, // Newest at the bottom, kept in view.
                  padding: EdgeInsets.fromLTRB(12.w, 8.h, 12.w, 8.h),
                  itemCount: msgs.length,
                  itemBuilder: (_, i) => AskBubble(
                    key: ValueKey(msgs[msgs.length - 1 - i].id),
                    message: msgs[msgs.length - 1 - i],
                    controller: c,
                  ),
                );
              }),
            ),
            _InputBar(
              controller: _input,
              focus: _focus,
              onSend: _send,
              busy: c.busy,
            ),
          ],
        ),
      ),
    );
  }
}

class _Intro extends StatelessWidget {
  const _Intro({required this.onPick});

  final ValueChanged<String> onPick;

  @override
  Widget build(BuildContext context) {
    final secondary = Theme.of(context).brightness == Brightness.dark
        ? AppColors.textSecondaryDark
        : AppColors.textSecondaryLight;
    return SingleChildScrollView(
      key: const Key('ask_intro'),
      padding: EdgeInsets.fromLTRB(20.w, 32.h, 20.w, 16.h),
      child: Column(
        children: [
          Icon(
            Icons.question_answer_outlined,
            size: 48.r,
            color: AppColors.primary,
          ),
          SizedBox(height: 12.h),
          Text(
            'ask.intro_title'.tr,
            textAlign: TextAlign.center,
            style: AppFonts.style(fontSize: 18.sp, fontWeight: FontWeight.w700),
          ),
          SizedBox(height: 6.h),
          Text(
            'ask.intro_message'.tr,
            textAlign: TextAlign.center,
            style: AppFonts.style(
              fontSize: 13.sp,
              color: secondary,
              height: 1.45,
            ),
          ),
          SizedBox(height: 20.h),
          Wrap(
            alignment: WrapAlignment.center,
            spacing: 8.w,
            runSpacing: 8.h,
            children: [
              for (final key in AskController.suggestionKeys)
                ActionChip(
                  key: Key(key),
                  label: Text(key.tr),
                  onPressed: () => onPick(key.tr),
                ),
            ],
          ),
        ],
      ),
    );
  }
}

class _InputBar extends StatelessWidget {
  const _InputBar({
    required this.controller,
    required this.focus,
    required this.onSend,
    required this.busy,
  });

  final TextEditingController controller;
  final FocusNode focus;
  final Future<void> Function([String?]) onSend;
  final RxBool busy;

  @override
  Widget build(BuildContext context) {
    return SafeArea(
      top: false,
      child: Padding(
        padding: EdgeInsets.fromLTRB(12.w, 4.h, 8.w, 10.h),
        child: Row(
          children: [
            Expanded(
              child: TextField(
                key: const Key('ask_input'),
                controller: controller,
                focusNode: focus,
                minLines: 1,
                maxLines: 4,
                maxLength: 500,
                textInputAction: TextInputAction.send,
                onSubmitted: (_) => onSend(),
                style: AppFonts.style(fontSize: 14.sp),
                decoration: InputDecoration(
                  hintText: 'ask.hint'.tr,
                  counterText: '',
                  isDense: true,
                  border: OutlineInputBorder(
                    borderRadius: BorderRadius.circular(24.r),
                  ),
                  contentPadding: EdgeInsets.symmetric(
                    horizontal: 16.w,
                    vertical: 10.h,
                  ),
                ),
              ),
            ),
            SizedBox(width: 4.w),
            Obx(
              () => IconButton.filled(
                key: const Key('ask_send'),
                tooltip: 'ask.send'.tr,
                onPressed: busy.value ? null : () => onSend(),
                icon: const Icon(Icons.send_rounded),
              ),
            ),
          ],
        ),
      ),
    );
  }
}
