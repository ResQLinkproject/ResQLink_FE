import 'package:flutter/material.dart';
import 'package:flutter/services.dart';

abstract final class AppColors {
  static const ink = Color(0xFF191F28), sub = Color(0xFF5B6673), icon = Color(0xFF6B7684), faint = Color(0xFF8B95A1);
  static const fill = Color(0xFFF2F4F6), track = Color(0xFFE5E8EB);
  static const blue = Color(0xFF2272EB), blueSoft = Color(0xFFE8F1FE), blueInk = Color(0xFF1B5FC7);
  static const red = Color(0xFFD22030), redSoft = Color(0xFFFFEEEE);
}

final appTheme = ThemeData(
  colorScheme: ColorScheme.fromSeed(seedColor: AppColors.blue, primary: AppColors.blue, error: AppColors.red),
  scaffoldBackgroundColor: Colors.white,
  fontFamily: 'Pretendard',
  textSelectionTheme: const TextSelectionThemeData(cursorColor: AppColors.blue, selectionHandleColor: AppColors.blue),
);

const _titleStyle = TextStyle(fontSize: 28, height: 1.35, fontWeight: FontWeight.w700, color: AppColors.ink, letterSpacing: -.4);
const bodyStyle = TextStyle(fontSize: 18, height: 1.45, color: AppColors.sub);

/// 한글은 기본으로 글자마다 줄이 바뀔 수 있어서 띄어쓰기에서만 바뀌게 하고,
/// 마지막 줄에 한 단어만 남지 않도록 줄 길이를 비슷하게 맞춘다.
class WordText extends StatelessWidget {
  const WordText(this.text, {super.key, this.style, this.textAlign});
  final String text;
  final TextStyle? style;
  final TextAlign? textAlign;

  @override
  Widget build(BuildContext context) {
    final joined = text.replaceAllMapped(RegExp(r'(\S)(?=\S)'), (m) => '${m[1]}\u2060');
    return LayoutBuilder(
      builder: (context, box) => ConstrainedBox(
        constraints: BoxConstraints(maxWidth: _balancedWidth(context, joined, box.maxWidth)),
        child: Text(joined, semanticsLabel: text, textAlign: textAlign, style: style),
      ),
    );
  }

  double _balancedWidth(BuildContext context, String joined, double max) {
    final painter = TextPainter(
      text: TextSpan(text: joined, style: DefaultTextStyle.of(context).style.merge(style)),
      textDirection: TextDirection.ltr,
      textScaler: MediaQuery.textScalerOf(context),
    );
    int lines(double width) => (painter..layout(maxWidth: width)).computeLineMetrics().length;
    final count = lines(max);
    var low = 0.0, high = max;
    while (count > 1 && high - low > 1) {
      final mid = (low + high) / 2;
      if (lines(mid) > count) {
        low = mid;
      } else {
        high = mid;
      }
    }
    painter.dispose();
    return high;
  }
}

/// 한 화면에 할 일 하나. 제목, 내용, 아래쪽 버튼.
class StepPage extends StatelessWidget {
  const StepPage({super.key, required this.title, this.sub, this.children = const [], this.actions = const [], this.error, this.canPop = true});
  final String title;
  final String? sub, error;
  final List<Widget> children, actions;
  final bool canPop;

  @override
  Widget build(BuildContext context) => Scaffold(
    body: SafeArea(
      child: Padding(
        padding: const EdgeInsets.fromLTRB(24, 0, 24, 16),
        child: Column(
          crossAxisAlignment: CrossAxisAlignment.start,
          children: [
            SizedBox(height: 56, child: canPop ? const _BackButton() : null),
            Expanded(
              child: SingleChildScrollView(
                child: Column(
                  crossAxisAlignment: CrossAxisAlignment.start,
                  children: [
                    const SizedBox(height: 12, width: double.infinity),
                    Semantics(header: true, child: Text(title, style: _titleStyle)),
                    if (sub != null) Padding(padding: const EdgeInsets.only(top: 10), child: WordText(sub!, style: bodyStyle)),
                    ...children,
                    const SizedBox(height: 16),
                  ],
                ),
              ),
            ),
            if (error != null) ErrorNote(error!),
            for (final (i, a) in actions.indexed) ...[if (i > 0) const SizedBox(height: 10), a],
          ],
        ),
      ),
    ),
  );
}

class _BackButton extends StatelessWidget {
  const _BackButton();

  @override
  Widget build(BuildContext context) => Transform.translate(
    offset: const Offset(-13, 0),
    child: IconButton(
      tooltip: '뒤로',
      iconSize: 22,
      constraints: const BoxConstraints(minWidth: 48, minHeight: 48),
      onPressed: () => Navigator.of(context).maybePop(),
      icon: const Icon(Icons.arrow_back_ios_new_rounded, color: AppColors.ink),
    ),
  );
}

class ErrorNote extends StatelessWidget {
  const ErrorNote(this.message, {super.key});
  final String message;

  @override
  Widget build(BuildContext context) => Semantics(
    liveRegion: true,
    child: Container(
      width: double.infinity,
      margin: const EdgeInsets.only(bottom: 12),
      padding: const EdgeInsets.all(14),
      decoration: BoxDecoration(color: AppColors.redSoft, borderRadius: BorderRadius.circular(14)),
      child: Row(
        children: [
          const Icon(Icons.error_rounded, color: AppColors.red, size: 24),
          const SizedBox(width: 10),
          Expanded(
            child: WordText(message, style: const TextStyle(fontSize: 17, height: 1.4, color: Color(0xFF9B1622), fontWeight: FontWeight.w500)),
          ),
        ],
      ),
    ),
  );
}

class AppButton extends StatelessWidget {
  const AppButton(this.label, {super.key, required this.onTap, this.soft = false, this.tall = false, this.danger = false, this.busy = false});
  final String label;
  final bool soft, tall, danger, busy;
  final VoidCallback? onTap;

  @override
  Widget build(BuildContext context) {
    final background = danger ? AppColors.red : (soft ? AppColors.blueSoft : AppColors.blue);
    final foreground = soft ? AppColors.blueInk : Colors.white;
    return SizedBox(
      width: double.infinity,
      child: FilledButton(
        onPressed: busy ? null : onTap,
        style: FilledButton.styleFrom(
          backgroundColor: background,
          foregroundColor: foreground,
          disabledBackgroundColor: busy ? background : AppColors.track,
          disabledForegroundColor: busy ? foreground : AppColors.sub,
          minimumSize: Size(0, tall ? 76 : 60),
          padding: const EdgeInsets.symmetric(horizontal: 12, vertical: 14),
          shape: RoundedRectangleBorder(borderRadius: BorderRadius.circular(16)),
          textStyle: TextStyle(fontFamily: 'Pretendard', fontSize: tall ? 22 : 19, fontWeight: FontWeight.w600),
        ),
        child: busy
            ? SizedBox.square(dimension: 24, child: CircularProgressIndicator(strokeWidth: 3, color: foreground, semanticsLabel: '처리 중'))
            : Text(label, textAlign: TextAlign.center),
      ),
    );
  }
}

class AppField extends StatefulWidget {
  const AppField({
    super.key,
    required this.label,
    required this.controller,
    this.error,
    this.hint,
    this.phone = false,
    this.number = false,
    this.secret = false,
    this.autofocus = false,
    this.maxLength = 30,
    this.autofill,
    this.onDone,
  });
  final String label;
  final TextEditingController controller;
  final String? error, hint, autofill;
  final bool phone, number, secret, autofocus;
  final int maxLength;
  final VoidCallback? onDone;

  @override
  State<AppField> createState() => _AppFieldState();
}

class _AppFieldState extends State<AppField> {
  bool _hidden = true;

  @override
  Widget build(BuildContext context) {
    OutlineInputBorder border(Color color) => OutlineInputBorder(
      borderRadius: BorderRadius.circular(14),
      borderSide: BorderSide(color: color, width: 2),
    );
    return Padding(
      padding: const EdgeInsets.only(top: 24),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          ExcludeSemantics(
            child: Text(widget.label, style: const TextStyle(fontSize: 17, fontWeight: FontWeight.w600, color: AppColors.sub)),
          ),
          const SizedBox(height: 8),
          Semantics(
            label: widget.label,
            child: TextField(
              controller: widget.controller,
              autofocus: widget.autofocus,
              obscureText: widget.secret && _hidden,
              keyboardType: widget.phone ? TextInputType.phone : (widget.number ? TextInputType.number : null),
              autofillHints: widget.autofill == null ? null : [widget.autofill!],
              inputFormatters: [
                if (widget.phone) PhoneFormatter() else LengthLimitingTextInputFormatter(widget.maxLength),
                if (widget.number) FilteringTextInputFormatter.digitsOnly,
              ],
              textInputAction: widget.onDone == null ? TextInputAction.next : TextInputAction.done,
              onSubmitted: widget.onDone == null ? null : (_) => widget.onDone!(),
              style: const TextStyle(fontSize: 21, fontWeight: FontWeight.w600, color: AppColors.ink),
              decoration: InputDecoration(
                hintText: widget.hint,
                hintStyle: const TextStyle(color: AppColors.icon, fontWeight: FontWeight.w400),
                errorText: widget.error,
                errorMaxLines: 3,
                errorStyle: const TextStyle(fontSize: 16, color: AppColors.red),
                filled: true,
                fillColor: AppColors.fill,
                contentPadding: const EdgeInsets.symmetric(horizontal: 16, vertical: 17),
                enabledBorder: border(Colors.transparent),
                focusedBorder: border(AppColors.blue),
                errorBorder: border(AppColors.red),
                focusedErrorBorder: border(AppColors.red),
                suffixIcon: widget.secret
                    ? IconButton(
                        tooltip: _hidden ? '비밀번호 보기' : '비밀번호 숨기기',
                        onPressed: () => setState(() => _hidden = !_hidden),
                        icon: Icon(_hidden ? Icons.visibility_rounded : Icons.visibility_off_rounded, color: AppColors.icon),
                      )
                    : null,
              ),
            ),
          ),
        ],
      ),
    );
  }
}

/// 숫자만 받아 하이픈을 넣어준다.
class PhoneFormatter extends TextInputFormatter {
  static String format(String input) {
    var d = input.replaceAll(RegExp(r'\D'), '');
    if (d.length > 11) d = d.substring(0, 11);
    final area = d.startsWith('02') ? 2 : 3;
    if (d.length <= area) return d;
    if (d.length <= area + 4) return '${d.substring(0, area)}-${d.substring(area)}';
    final last = d.length > area + 7 ? area + 4 : area + 3;
    return '${d.substring(0, area)}-${d.substring(area, last)}-${d.substring(last)}';
  }

  @override
  TextEditingValue formatEditUpdate(TextEditingValue oldValue, TextEditingValue newValue) {
    final text = format(newValue.text);
    // 가운데를 고칠 때 커서가 끝으로 튀지 않도록 커서 앞 숫자 개수를 지킨다.
    final cursor = newValue.selection.baseOffset.clamp(0, newValue.text.length);
    final digits = newValue.text.substring(0, cursor).replaceAll(RegExp(r'\D'), '').length;
    var offset = 0;
    for (var seen = 0; offset < text.length && seen < digits; offset++) {
      if (text[offset] != '-') seen++;
    }
    return TextEditingValue(text: text, selection: TextSelection.collapsed(offset: offset));
  }
}

class ChoiceButtons extends StatelessWidget {
  const ChoiceButtons({super.key, required this.label, required this.options, required this.value, required this.onChanged});
  final String label;
  final List<String> options;
  final String? value;
  final ValueChanged<String> onChanged;

  @override
  Widget build(BuildContext context) => Padding(
    padding: const EdgeInsets.only(top: 24),
    child: Column(
      crossAxisAlignment: CrossAxisAlignment.start,
      children: [
        Text(label, style: const TextStyle(fontSize: 17, fontWeight: FontWeight.w600, color: AppColors.sub)),
        const SizedBox(height: 10),
        Wrap(
          spacing: 8,
          runSpacing: 8,
          children: [
            for (final o in options)
              Semantics(
                selected: o == value,
                child: TextButton(
                  onPressed: () => onChanged(o),
                  style: TextButton.styleFrom(
                    backgroundColor: o == value ? AppColors.blue : AppColors.fill,
                    foregroundColor: o == value ? Colors.white : AppColors.ink,
                    minimumSize: const Size(64, 50),
                    padding: const EdgeInsets.symmetric(horizontal: 18, vertical: 12),
                    shape: RoundedRectangleBorder(borderRadius: BorderRadius.circular(14)),
                    textStyle: const TextStyle(fontFamily: 'Pretendard', fontSize: 18, fontWeight: FontWeight.w600),
                  ),
                  child: Text(o),
                ),
              ),
          ],
        ),
      ],
    ),
  );
}

/// 누르면 다음 화면으로 가는 줄.
class MenuRow extends StatelessWidget {
  const MenuRow({super.key, required this.title, this.sub, this.icon, this.onTap, this.subLines = 1});
  final int subLines;
  final String title;
  final String? sub;
  final IconData? icon;
  final VoidCallback? onTap;

  @override
  Widget build(BuildContext context) => InkWell(
    onTap: onTap,
    borderRadius: BorderRadius.circular(14),
    child: Padding(
      padding: const EdgeInsets.symmetric(vertical: 13),
      child: Row(
        children: [
          if (icon != null) ...[
            Container(
              width: 46,
              height: 46,
              decoration: BoxDecoration(color: AppColors.fill, borderRadius: BorderRadius.circular(15)),
              child: Icon(icon, color: const Color(0xFF4E5968), size: 25),
            ),
            const SizedBox(width: 14),
          ],
          Expanded(
            child: Column(
              crossAxisAlignment: CrossAxisAlignment.start,
              children: [
                Text(title, style: const TextStyle(fontSize: 19, height: 1.35, fontWeight: FontWeight.w600, color: AppColors.ink)),
                if (sub != null)
                  Text(sub!, maxLines: subLines, overflow: TextOverflow.ellipsis, style: const TextStyle(fontSize: 16, height: 1.4, color: AppColors.sub)),
              ],
            ),
          ),
          // 아이콘 안쪽 여백만큼 밀어서 화살표 끝을 버튼 오른쪽 끝에 맞춘다.
          if (onTap != null)
            Transform.translate(offset: const Offset(8, 0), child: const Icon(Icons.chevron_right_rounded, color: AppColors.faint, size: 26)),
        ],
      ),
    ),
  );
}

/// 되돌리기 어려운 일을 하기 전에 한 번 더 묻는다.
Future<bool> confirm(BuildContext context, {required String title, required String body, required String action}) async =>
    await showModalBottomSheet<bool>(
      context: context,
      backgroundColor: Colors.white,
      isScrollControlled: true,
      shape: const RoundedRectangleBorder(borderRadius: BorderRadius.vertical(top: Radius.circular(24))),
      builder: (context) => SafeArea(
        child: SingleChildScrollView(
          padding: const EdgeInsets.fromLTRB(24, 28, 24, 16),
          child: Column(
            mainAxisSize: MainAxisSize.min,
            crossAxisAlignment: CrossAxisAlignment.start,
            children: [
              Text(title, style: _titleStyle.copyWith(fontSize: 24)),
              const SizedBox(height: 10),
              WordText(body, style: bodyStyle),
              const SizedBox(height: 28),
              AppButton(action, danger: true, onTap: () => Navigator.pop(context, true)),
              const SizedBox(height: 10),
              AppButton('취소', soft: true, onTap: () => Navigator.pop(context, false)),
            ],
          ),
        ),
      ),
    ) ??
    false;

extension Push on BuildContext {
  Future<T?> push<T>(Widget page) => Navigator.of(this).push<T>(MaterialPageRoute(builder: (_) => page));
}
