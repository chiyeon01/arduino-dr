import 'package:arduino_checker/constants/fonts.dart';
import 'package:arduino_checker/constants/arduino_sensors.dart';
import 'package:arduino_checker/constants/colors.dart';
import 'package:arduino_checker/models/arduino_sensor.dart';
import 'package:flutter/cupertino.dart';

/// 센서 찾기 다이얼로그.
///
/// 아두이노 공식 문서의 센서 목록을 ListView로 보여주고 검색할 수 있다.
/// 목록에 없으면 '링크 첨부하기'로 센서 이름과 링크를 직접 넣는다.
/// 고르면 SensorRequest를 돌려주며 닫히고, 취소하면 null.
class SensorSearchDialog extends StatefulWidget {
  final List<ArduinoSensor> sensors;

  SensorSearchDialog({super.key, List<ArduinoSensor>? sensors})
      : sensors = sensors ?? arduinoSensors;

  @override
  State<SensorSearchDialog> createState() => _SensorSearchDialogState();
}

class _SensorSearchDialogState extends State<SensorSearchDialog> {
  final searchController = TextEditingController();
  final nameController = TextEditingController();
  final linkController = TextEditingController();

  String query = '';
  bool isLinkMode = false;
  String? linkError;

  @override
  void dispose() {
    searchController.dispose();
    nameController.dispose();
    linkController.dispose();
    super.dispose();
  }

  void selectSensor(ArduinoSensor sensor) {
    Navigator.pop(
      context,
      SensorRequest(name: sensor.name, url: sensor.url, sensor: sensor),
    );
  }

  void openLinkMode() {
    setState(() {
      isLinkMode = true;
      linkError = null;
      // 검색하던 글을 센서 이름 칸에 미리 넣어준다.
      if (nameController.text.isEmpty) {
        nameController.text = query.trim();
      }
    });
  }

  void submitLink() {
    final link = linkController.text.trim();
    final uri = Uri.tryParse(link);
    final isValid = uri != null &&
        (uri.scheme == 'http' || uri.scheme == 'https') &&
        uri.host.isNotEmpty;
    if (!isValid) {
      setState(() => linkError = 'http:// 또는 https://로 시작하는 주소를 넣어주세요.');
      return;
    }

    final name = nameController.text.trim();
    Navigator.pop(
      context,
      SensorRequest(name: name.isEmpty ? '이름 모르는 센서' : name, url: link),
    );
  }

  @override
  Widget build(BuildContext context) {
    // CupertinoAlertDialog는 너비가 270으로 고정이라 작아서,
    // 같은 iOS 느낌의 팝업 표면(CupertinoPopupSurface)으로 더 크게 만든다.
    final media = MediaQuery.of(context);
    final width = (media.size.width - 40).clamp(0.0, 520.0);
    final height = isLinkMode
        ? (media.size.height * 0.5).clamp(0.0, 380.0)
        : (media.size.height * 0.75).clamp(0.0, 680.0);

    return Center(
      child: Padding(
        padding: EdgeInsets.only(bottom: media.viewInsets.bottom),
        child: SizedBox(
          width: width,
          height: height,
          child: CupertinoPopupSurface(
            child: Column(
              crossAxisAlignment: CrossAxisAlignment.stretch,
              children: [
                Padding(
                  padding: EdgeInsets.fromLTRB(20, 22, 20, 4),
                  child: Text(
                    isLinkMode ? '링크 첨부하기' : '센서 찾기',
                    textAlign: TextAlign.center,
                    style: appText(
                      fontSize: 22,
                      fontWeight: FontWeight.w700,
                      color: CupertinoColors.label,
                    ),
                  ),
                ),
                Expanded(
                  child: Padding(
                    padding: EdgeInsets.fromLTRB(16, 12, 16, 12),
                    child: isLinkMode ? buildLinkForm() : buildSensorList(),
                  ),
                ),
                Container(height: 0.5, color: CupertinoColors.separator),
                buildActions(),
              ],
            ),
          ),
        ),
      ),
    );
  }

  Widget buildActions() {
    if (!isLinkMode) {
      return _DialogAction(
        label: '취소',
        onPressed: () => Navigator.pop(context),
      );
    }
    return Row(
      children: [
        Expanded(
          child: _DialogAction(
            label: '목록으로',
            isMuted: true,
            onPressed: () => setState(() => isLinkMode = false),
          ),
        ),
        Container(width: 0.5, height: 56, color: CupertinoColors.separator),
        Expanded(
          child: _DialogAction(
            label: '확인',
            isBold: true,
            onPressed: submitLink,
          ),
        ),
      ],
    );
  }

  Widget buildSensorList() {
    final results =
        widget.sensors.where((sensor) => sensor.matches(query)).toList();

    return Column(
      crossAxisAlignment: CrossAxisAlignment.stretch,
      children: [
        CupertinoSearchTextField(
          controller: searchController,
          placeholder: '센서 이름으로 검색',
          style: appText(fontSize: 17),
          itemSize: 22,
          padding: EdgeInsets.symmetric(horizontal: 8, vertical: 12),
          onChanged: (value) => setState(() => query = value),
        ),
        SizedBox(height: 8),
        Expanded(
          child: results.isEmpty
              ? Center(
                  child: Text(
                    '검색 결과가 없어요.\n아래에서 링크를 붙여주세요.',
                    textAlign: TextAlign.center,
                    style: appText(
                      fontSize: 16,
                      height: 1.5,
                      color: CupertinoColors.secondaryLabel,
                    ),
                  ),
                )
              : ListView.separated(
                  padding: EdgeInsets.zero,
                  itemCount: results.length,
                  separatorBuilder: (context, index) =>
                      Container(height: 0.5, color: CupertinoColors.separator),
                  itemBuilder: (context, index) {
                    final sensor = results[index];
                    return _SensorRow(
                      sensor: sensor,
                      onTap: () => selectSensor(sensor),
                    );
                  },
                ),
        ),
        SizedBox(height: 12),
        // 목록에 없을 때 바로 보이도록 링크 첨부 버튼은 목록 아래에 항상 둔다.
        _LinkButton(onTap: openLinkMode),
      ],
    );
  }

  Widget buildLinkForm() {
    return ListView(
      padding: EdgeInsets.zero,
      children: [
        Text(
          '목록에 없으면 설명 페이지 링크를 붙여주세요.',
          style: appText(fontSize: 15, color: CupertinoColors.secondaryLabel),
        ),
        SizedBox(height: 14),
        CupertinoTextField(
          controller: nameController,
          placeholder: '센서 이름 (예: HC-SR04)',
          padding: EdgeInsets.all(12),
          style: appText(fontSize: 17),
        ),
        SizedBox(height: 10),
        CupertinoTextField(
          controller: linkController,
          placeholder: 'https://',
          padding: EdgeInsets.all(12),
          keyboardType: TextInputType.url,
          autocorrect: false,
          style: appText(fontSize: 17),
          onSubmitted: (_) => submitLink(),
        ),
        if (linkError != null) ...[
          SizedBox(height: 8),
          Text(
            linkError!,
            style: appText(fontSize: 14, color: mainColor),
          ),
        ],
      ],
    );
  }
}

class _SensorRow extends StatelessWidget {
  final ArduinoSensor sensor;
  final VoidCallback onTap;

  const _SensorRow({required this.sensor, required this.onTap});

  @override
  Widget build(BuildContext context) {
    return CupertinoButton(
      padding: EdgeInsets.symmetric(vertical: 12, horizontal: 4),
      minimumSize: Size(0, 0),
      onPressed: onTap,
      child: Row(
        children: [
          Expanded(
            child: Column(
              crossAxisAlignment: CrossAxisAlignment.start,
              children: [
                Text(
                  sensor.koreanName,
                  style: appText(
                    fontSize: 17,
                    fontWeight: FontWeight.w600,
                    color: CupertinoColors.label,
                  ),
                ),
                SizedBox(height: 3),
                Text(
                  '${sensor.category} · ${sensor.name}',
                  style: appText(
                    fontSize: 13,
                    color: CupertinoColors.secondaryLabel,
                  ),
                ),
              ],
            ),
          ),
          Icon(
            CupertinoIcons.chevron_right,
            size: 18,
            color: CupertinoColors.tertiaryLabel,
          ),
        ],
      ),
    );
  }
}

/// 목록 아래에 늘 보이는 '링크 첨부하기' 버튼.
class _LinkButton extends StatelessWidget {
  final VoidCallback onTap;

  const _LinkButton({required this.onTap});

  @override
  Widget build(BuildContext context) {
    return CupertinoButton(
      padding: EdgeInsets.zero,
      minimumSize: Size(0, 0),
      onPressed: onTap,
      child: Container(
        padding: EdgeInsets.symmetric(vertical: 14, horizontal: 12),
        decoration: BoxDecoration(
          color: mainColor.withValues(alpha: 0.08),
          borderRadius: BorderRadius.circular(14),
          border: Border.all(color: mainColor.withValues(alpha: 0.4)),
        ),
        child: Row(
          mainAxisAlignment: MainAxisAlignment.center,
          children: [
            Icon(CupertinoIcons.link, size: 20, color: mainColor),
            SizedBox(width: 8),
            Flexible(
              child: Text(
                '찾는 센서가 없나요? 링크 붙이기',
                textAlign: TextAlign.center,
                style: appText(
                  fontSize: 16,
                  fontWeight: FontWeight.w700,
                  color: mainColor,
                ),
              ),
            ),
          ],
        ),
      ),
    );
  }
}

/// 다이얼로그 맨 아래의 iOS식 버튼. (취소, 확인 등)
class _DialogAction extends StatelessWidget {
  final String label;
  final VoidCallback onPressed;
  final bool isBold;
  final bool isMuted;

  const _DialogAction({
    required this.label,
    required this.onPressed,
    this.isBold = false,
    this.isMuted = false,
  });

  @override
  Widget build(BuildContext context) {
    return CupertinoButton(
      padding: EdgeInsets.symmetric(vertical: 16),
      minimumSize: Size(0, 0),
      onPressed: onPressed,
      child: Text(
        label,
        style: appText(
          fontSize: 18,
          fontWeight: isBold ? FontWeight.w700 : FontWeight.w400,
          color: isMuted ? CupertinoColors.secondaryLabel : mainColor,
        ),
      ),
    );
  }
}
