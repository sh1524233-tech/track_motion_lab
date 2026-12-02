import 'dart:math' as math;
import 'package:flutter/material.dart';
import 'package:file_picker/file_picker.dart';
import 'package:file_picker_web/file_picker_web.dart';
import 'package:video_player/video_player.dart';
void main() {
  runApp(const TrackMotionLab());
}

class TrackMotionLab extends StatelessWidget {
  const TrackMotionLab({super.key});

  @override
  Widget build(BuildContext context) {
    return MaterialApp(
      debugShowCheckedModeBanner: false,
      title: 'TRACK MOTION LAB',
      theme: ThemeData(
        brightness: Brightness.dark,
        scaffoldBackgroundColor: const Color(0xFF101820),
        colorScheme: ColorScheme.fromSeed(
          seedColor: const Color(0xFF00C2A8),
          brightness: Brightness.dark,
        ),
        useMaterial3: true,
      ),
      home: const HomeScreen(),
    );
  }
}

// --------------------------------------------------
// ホーム画面
// --------------------------------------------------

class HomeScreen extends StatelessWidget {
  const HomeScreen({super.key});

  @override
  Widget build(BuildContext context) {
    return Scaffold(
      appBar: AppBar(
        title: const Text(
          'TRACK MOTION LAB',
          style: TextStyle(
            fontWeight: FontWeight.bold,
            letterSpacing: 1.5,
          ),
        ),
        backgroundColor: const Color(0xFF172630),
      ),
      body: SingleChildScrollView(
        padding: const EdgeInsets.all(20),
        child: Column(
          crossAxisAlignment: CrossAxisAlignment.start,
          children: [
            const SizedBox(height: 20),
            const Text(
              'SPRINT ANALYSIS',
              style: TextStyle(
                color: Color(0xFF00C2A8),
                fontSize: 14,
                fontWeight: FontWeight.bold,
                letterSpacing: 2,
              ),
            ),
            const SizedBox(height: 8),
            const Text(
              '動きを、データに。',
              style: TextStyle(
                fontSize: 28,
                fontWeight: FontWeight.bold,
              ),
            ),
            const SizedBox(height: 30),
            _menuCard(
              context,
              Icons.video_library,
              '動画分析',
              '走行動画を読み込んで分析する',
              const VideoAnalysisScreen(),
            ),
            _menuCard(
              context,
              Icons.analytics,
              '分析データ',
              '測定結果や記録を確認する',
              const PlaceholderScreen(title: '分析データ'),
            ),
            _menuCard(
              context,
              Icons.person,
              '選手プロフィール',
              '選手情報や競技記録を管理する',
              const PlaceholderScreen(title: '選手プロフィール'),
            ),
            _menuCard(
              context,
              Icons.settings,
              '設定',
              'アプリの設定を変更する',
              const PlaceholderScreen(title: '設定'),
            ),
          ],
        ),
      ),
    );
  }

  Widget _menuCard(
    BuildContext context,
    IconData icon,
    String title,
    String subtitle,
    Widget page,
  ) {
    return Card(
      color: const Color(0xFF1B2B36),
      margin: const EdgeInsets.only(bottom: 14),
      child: ListTile(
        onTap: () {
          Navigator.push(
            context,
            MaterialPageRoute(builder: (_) => page),
          );
        },
        leading: Icon(
          icon,
          color: const Color(0xFF00C2A8),
          size: 30,
        ),
        title: Text(
          title,
          style: const TextStyle(fontWeight: FontWeight.bold),
        ),
        subtitle: Text(subtitle),
        trailing: const Icon(Icons.arrow_forward_ios, size: 16),
      ),
    );
  }
}

// --------------------------------------------------
// 未実装メニュー
// --------------------------------------------------

class PlaceholderScreen extends StatelessWidget {
  final String title;

  const PlaceholderScreen({super.key, required this.title});

  @override
  Widget build(BuildContext context) {
    return Scaffold(
      appBar: AppBar(title: Text(title)),
      body: Center(
        child: Text('$title は今後実装予定です'),
      ),
    );
  }
}

// --------------------------------------------------
// 動画分析画面
// --------------------------------------------------
// --------------------------------------------------
// 関節マーカーのデータ
// --------------------------------------------------
double calculateJointAngle(
  Offset pointA,
  Offset pointB,
  Offset pointC,
) {
  final vectorBA = pointA - pointB;
  final vectorBC = pointC - pointB;

  final dotProduct =
      vectorBA.dx * vectorBC.dx +
      vectorBA.dy * vectorBC.dy;

  final lengthBA = math.sqrt(
    vectorBA.dx * vectorBA.dx +
    vectorBA.dy * vectorBA.dy,
  );

  final lengthBC = math.sqrt(
    vectorBC.dx * vectorBC.dx +
    vectorBC.dy * vectorBC.dy,
  );

  if (lengthBA == 0 || lengthBC == 0) {
    return 0;
  }

  final cosine = (dotProduct / (lengthBA * lengthBC))
      .clamp(-1.0, 1.0);

  return math.acos(cosine) * 180 / math.pi;
}
class JointMarker {
  const JointMarker({
    required this.id,
    required this.label,
    required this.x,
    required this.y,
    required this.timestamp,
  });

  final int id;
  final String label;

  // 動画表示領域に対する相対座標（0.0～1.0）
  final double x;
  final double y;

  // マーカーを指定した動画時間
  final Duration timestamp;
}
class KneeAngleRecord {
  const KneeAngleRecord({
    required this.timestamp,
    required this.angle,
  });

  final Duration timestamp;
  final double angle;
}
class VideoAnalysisScreen extends StatefulWidget {
  const VideoAnalysisScreen({super.key});

  @override
  State<VideoAnalysisScreen> createState() =>
      _VideoAnalysisScreenState();
}

class _VideoAnalysisScreenState extends State<VideoAnalysisScreen> {
  VideoPlayerController? controller;
  // --------------------------------------------------
  // 関節マーカー管理
  // --------------------------------------------------

  final List<JointMarker> _jointMarkers = [];
final List<KneeAngleRecord> _kneeAngleRecords = [];
  int _nextMarkerId = 0;

  String _selectedJointLabel = '股関節';
  bool isLoading = false;
  String? videoName;
  String? loadError;
  String statusMessage = '動画を選択してください';

  int? videoBytes;
  double playbackSpeed = 1.0;

  // 21.50fpsの動画を目安にした簡易コマ送り間隔
  // ブラウザのseek精度により、厳密な1フレーム送りとは限りません。
  static const int frameIntervalMicroseconds = 46512;

  // ------------------------------------------------
  // 動画読み込み
  // ------------------------------------------------

  Future<void> selectVideo() async {
    if (isLoading) return;

    debugPrint('========== VIDEO PICK START ==========');

    setState(() {
      isLoading = true;
      loadError = null;
      statusMessage = 'ファイル選択を開始しています...';
    });

    VideoPlayerController? newController;

    try {
      debugPrint('① 動画選択を開始');

      // file_picker 13.x の単一ファイル選択
     final file = await FilePicker.pickFile(
  type: FileType.video,
  webOptions: const FilePickerWebOptions(
    cancelUploadOnWindowBlur: false,
  ),
);

      debugPrint('② ファイル選択結果: $file');

      if (file == null) {
        debugPrint('③ ファイル選択がキャンセルされました');

        if (mounted) {
          setState(() {
            isLoading = false;
            statusMessage = '動画の選択がキャンセルされました';
          });
        }
        return;
      }

      debugPrint('④ ファイル取得成功: ${file.name}');
      debugPrint('File URI: ${file.uri}');
      debugPrint('File extension: ${file.extension}');

      if (mounted) {
        setState(() {
          statusMessage = '動画ファイルの情報を確認しています...';
        });
      }

      // ファイルサイズを取得
      final length = await file.length();

      debugPrint('File length: $length');

      if (length == null || length <= 0) {
        throw Exception('動画ファイルのサイズを取得できませんでした。');
      }

      // Web版ではfile_pickerが返すURIを直接利用する。
      // 動画全体をreadAsBytes()で読み込まない。
      final videoUri = file.uri;

      debugPrint('⑤ 動画URIを確認: $videoUri');

      if (videoUri.scheme != 'blob' &&
          videoUri.scheme != 'data' &&
          videoUri.scheme != 'http' &&
          videoUri.scheme != 'https') {
        throw Exception(
          'ブラウザで利用できない動画URIです: ${videoUri.scheme}',
        );
      }

      if (mounted) {
        setState(() {
          statusMessage = '動画を初期化しています...';
        });
      }

      debugPrint('⑥ 動画プレイヤーを初期化します');

      newController = VideoPlayerController.networkUrl(
        videoUri,
      );

      await newController.initialize();

      debugPrint('⑦ 動画初期化成功');
      debugPrint(
        'Video duration: ${newController.value.duration}',
      );
      debugPrint(
        'Video aspect ratio: ${newController.value.aspectRatio}',
      );

      if (!mounted) {
        await newController.dispose();
        return;
      }

      // 新しい動画の初期化に成功した場合だけ古い動画を解放
      final oldController = controller;

      oldController?.removeListener(_onVideoChanged);
      await oldController?.dispose();

      controller = newController;
      controller!.addListener(_onVideoChanged);

      setState(() {
        videoName = file.name;
        videoBytes = length;
        playbackSpeed = 1.0;
        isLoading = false;
        loadError = null;
        statusMessage = '動画の読み込みが完了しました';
      });

      debugPrint('========== VIDEO LOAD SUCCESS ==========');
      debugPrint('Name: ${file.name}');
      debugPrint('Bytes: $length');
      debugPrint('=========================================');
    } catch (error, stackTrace) {
      debugPrint('========== VIDEO LOAD ERROR ==========');
      debugPrint('Error type: ${error.runtimeType}');
      debugPrint('Error detail: $error');
      debugPrint('Stack trace: $stackTrace');
      debugPrint('======================================');

      await newController?.dispose();

      if (!mounted) return;

      final message = _makeUserFriendlyError(error);

      setState(() {
        isLoading = false;
        loadError = message;
        statusMessage = '動画の読み込みに失敗しました';
      });

      ScaffoldMessenger.of(context).showSnackBar(
        SnackBar(
          content: Text(message),
          duration: const Duration(seconds: 8),
        ),
      );
    }
  }

  // ------------------------------------------------
  // エラー表示
  // ------------------------------------------------

  String _makeUserFriendlyError(Object error) {
    final message = error.toString().toLowerCase();

    if (message.contains('codec') ||
        message.contains('format') ||
        message.contains('not supported')) {
      return 'この動画の形式またはコーデックは、Edgeで再生できない可能性があります。';
    }

    if (message.contains('uri')) {
      return '動画ファイルの参照先を取得できませんでした。';
    }

    if (message.contains('size')) {
      return '動画ファイルのサイズを取得できませんでした。';
    }

    return '動画の読み込みに失敗しました。ターミナルの詳細ログを確認してください。\n$error';
  }

  // ------------------------------------------------
  // 動画状態の更新
  // ------------------------------------------------

  void _onVideoChanged() {
    if (!mounted) return;
    setState(() {});
  }

  // ------------------------------------------------
  // 再生・一時停止
  // ------------------------------------------------

  Future<void> togglePlayback() async {
    final video = controller;

    if (video == null || !video.value.isInitialized) {
      return;
    }

    try {
      if (video.value.isPlaying) {
        await video.pause();
      } else {
        await video.play();
      }
    } catch (error, stackTrace) {
      debugPrint('Playback error: $error');
      debugPrint('$stackTrace');
      _showMessage('動画を再生できませんでした。');
    }
  }

  // ------------------------------------------------
  // 再生速度変更
  // ------------------------------------------------

  Future<void> changeSpeed() async {
    final video = controller;

    if (video == null || !video.value.isInitialized) {
      return;
    }

    final nextSpeed = playbackSpeed == 1.0 ? 0.5 : 1.0;

    try {
      await video.setPlaybackSpeed(nextSpeed);

      if (!mounted) return;

      setState(() {
        playbackSpeed = nextSpeed;
      });
    } catch (error, stackTrace) {
      debugPrint('Playback speed error: $error');
      debugPrint('$stackTrace');
      _showMessage('再生速度を変更できませんでした。');
    }
  }

  // ------------------------------------------------
  // コマ送り・コマ戻し
  // ------------------------------------------------

  Future<void> moveFrame(int direction) async {
    final video = controller;

    if (video == null || !video.value.isInitialized) {
      return;
    }

    try {
      final current = video.value.position;
      final duration = video.value.duration;

      final nextMicroseconds =
          current.inMicroseconds +
          direction * frameIntervalMicroseconds;

      final safeMicroseconds = nextMicroseconds
          .clamp(0, duration.inMicroseconds)
          .toInt();

      await video.pause();

      await video.seekTo(
        Duration(microseconds: safeMicroseconds),
      );
    } catch (error, stackTrace) {
      debugPrint('Frame seek error: $error');
      debugPrint('$stackTrace');
      _showMessage('コマ送りに失敗しました。');
    }
  }

  // ------------------------------------------------
  // メッセージ
  // ------------------------------------------------

  void _showMessage(String message) {
    if (!mounted) return;

    ScaffoldMessenger.of(context).showSnackBar(
      SnackBar(content: Text(message)),
    );
  }

  // ------------------------------------------------
  // 時間表示
  // ------------------------------------------------

  String _formatDuration(Duration duration) {
    final minutes = duration.inMinutes;
    final seconds = duration.inSeconds % 60;
    final hundredths =
        (duration.inMilliseconds % 1000) ~/ 10;

    return '${minutes.toString().padLeft(2, '0')}:'
        '${seconds.toString().padLeft(2, '0')}.'
        '${hundredths.toString().padLeft(2, '0')}';
  }

  // ------------------------------------------------
  // ファイルサイズ表示
  // ------------------------------------------------

  String _formatFileSize(int? bytes) {
    if (bytes == null) return 'サイズ不明';

    if (bytes < 1024 * 1024) {
      return '${(bytes / 1024).toStringAsFixed(1)} KB';
    }

    return '${(bytes / (1024 * 1024)).toStringAsFixed(2)} MB';
  }

  // ------------------------------------------------
  // 終了処理
  // ------------------------------------------------
// --------------------------------------------------
// 関節マーカーの追加
// --------------------------------------------------

void _addJointMarker(Offset position, Size size) {
  if (size.width <= 0 || size.height <= 0) return;

  final x = (position.dx / size.width).clamp(0.0, 1.0);
  final y = (position.dy / size.height).clamp(0.0, 1.0);

  final currentController = controller;
  if (currentController == null ||
      !currentController.value.isInitialized) {
    return;
  }

  setState(() {
    _jointMarkers.add(
      JointMarker(
        id: _nextMarkerId++,
        label: _selectedJointLabel,
        x: x,
        y: y,
        timestamp: currentController.value.position,
      ),
    );
  });
}
  // --------------------------------------------------
  // 関節マーカーのドラッグ移動
  // --------------------------------------------------

  void _moveJointMarker(int id, Offset delta, Size size) {
    if (size.width <= 0 || size.height <= 0) return;

    final index = _jointMarkers.indexWhere(
      (marker) => marker.id == id,
    );

    if (index == -1) return;

    final marker = _jointMarkers[index];

    final newX = (marker.x + delta.dx / size.width)
        .clamp(0.0, 1.0)
        .toDouble();

    final newY = (marker.y + delta.dy / size.height)
        .clamp(0.0, 1.0)
        .toDouble();

    setState(() {
      _jointMarkers[index] = JointMarker(
        id: marker.id,
        label: marker.label,
        x: newX,
        y: newY,
        timestamp: marker.timestamp,
      );
    });
  }
    void _deleteJointMarker(int id) {
    setState(() {
      _jointMarkers.removeWhere(
        (marker) => marker.id == id,
      );
    });
  }
  double? get _currentKneeAngle {
  final video = controller;

  if (video == null ||
      !video.value.isInitialized ||
      video.value.isPlaying) {
    return null;
  }

  final currentPosition = video.value.position;

  final markersAtCurrentFrame = _jointMarkers
      .where((marker) => marker.timestamp == currentPosition)
      .toList();

  JointMarker? findMarker(String label) {
    for (final marker in markersAtCurrentFrame.reversed) {
      if (marker.label == label) {
        return marker;
      }
    }
    return null;
  }

  final hip = findMarker('股関節');
  final knee = findMarker('膝関節');
  final ankle = findMarker('足関節');

  if (hip == null || knee == null || ankle == null) {
    return null;
  }

  final videoSize = video.value.size;

  return calculateJointAngle(
    Offset(hip.x * videoSize.width, hip.y * videoSize.height),
    Offset(knee.x * videoSize.width, knee.y * videoSize.height),
    Offset(ankle.x * videoSize.width, ankle.y * videoSize.height),
  );
}
void _recordKneeAngle() {
  final video = controller;
  final angle = _currentKneeAngle;

  if (video == null || angle == null) {
    return;
  }

  final timestamp = video.value.position;

  setState(() {
    final existingIndex = _kneeAngleRecords.indexWhere(
      (record) => record.timestamp == timestamp,
    );

    final newRecord = KneeAngleRecord(
      timestamp: timestamp,
      angle: angle,
    );

    if (existingIndex >= 0) {
      _kneeAngleRecords[existingIndex] = newRecord;
    } else {
      _kneeAngleRecords.add(newRecord);
      _kneeAngleRecords.sort(
        (a, b) => a.timestamp.compareTo(b.timestamp),
      );
    }
  });
}
  @override
  void dispose() {
    final oldController = controller;

    oldController?.removeListener(_onVideoChanged);
    oldController?.dispose();

    super.dispose();
  }

  // ------------------------------------------------
  // 画面表示
  // ------------------------------------------------

  @override
  Widget build(BuildContext context) {
    final video = controller;

    final hasVideo =
        video != null && video.value.isInitialized;

    return Scaffold(
      appBar: AppBar(
        title: const Text('動画分析'),
        backgroundColor: const Color(0xFF172630),
      ),
      body: SingleChildScrollView(
        padding: const EdgeInsets.all(20),
        child: Column(
          crossAxisAlignment: CrossAxisAlignment.start,
          children: [
            const Text(
              'VIDEO ANALYSIS',
              style: TextStyle(
                color: Color(0xFF00C2A8),
                fontWeight: FontWeight.bold,
                letterSpacing: 2,
              ),
            ),

            const SizedBox(height: 10),

            const Text(
              '走りを、可視化する。',
              style: TextStyle(
                fontSize: 26,
                fontWeight: FontWeight.bold,
              ),
            ),

            const SizedBox(height: 25),

            // 動画表示エリア
            Container(
              width: double.infinity,
              constraints: const BoxConstraints(
                minHeight: 230,
              ),
              decoration: BoxDecoration(
                color: const Color(0xFF1B2B36),
                borderRadius: BorderRadius.circular(16),
              ),
              child: isLoading
                  ? const SizedBox(
                      height: 230,
                      child: Center(
                        child: Column(
                          mainAxisAlignment:
                              MainAxisAlignment.center,
                          children: [
                            CircularProgressIndicator(
                              color: Color(0xFF00C2A8),
                            ),
                            SizedBox(height: 16),
                            Text('動画を読み込んでいます...'),
                          ],
                        ),
                      ),
                    )
                  : hasVideo
                      ? Column(
                          children: [
                         AspectRatio(
  aspectRatio: video.value.aspectRatio,
  child: LayoutBuilder(
    builder: (context, constraints) {
      return GestureDetector(
        behavior: HitTestBehavior.opaque,
      onTapUp: (details) {
          debugPrint('VIDEO TAP DETECTED');

          _addJointMarker(
            details.localPosition,
            Size(
              constraints.maxWidth,
              constraints.maxHeight,
            ),
          );
        },
        child: Stack(
          fit: StackFit.expand,
          children: [
          IgnorePointer(
  child: VideoPlayer(video),
),
..._jointMarkers.map((marker) {
  return Positioned(
    left: marker.x * constraints.maxWidth - 10,
    top: marker.y * constraints.maxHeight - 10,
    child: GestureDetector(
      behavior: HitTestBehavior.opaque,
            onLongPress: () {
        _deleteJointMarker(marker.id);
      },
      onPanUpdate: (details) {
        _moveJointMarker(
          marker.id,
          details.delta,
          Size(
            constraints.maxWidth,
            constraints.maxHeight,
          ),
        );
      },
      child: Row(
        mainAxisSize: MainAxisSize.min,
        children: [
          // 関節マーカー
          Container(
            width: 20,
            height: 20,
            decoration: BoxDecoration(
              color: const Color(0xFF00C2A8),
              shape: BoxShape.circle,
              border: Border.all(
                color: Colors.white,
                width: 2,
              ),
            ),
          ),

          const SizedBox(width: 6),

          // 関節名
          Container(
            padding: const EdgeInsets.symmetric(
              horizontal: 6,
              vertical: 3,
            ),
            decoration: BoxDecoration(
              color: const Color(0xDD101820),
              borderRadius: BorderRadius.circular(4),
              border: Border.all(
                color: const Color(0xFF00C2A8),
              ),
            ),
            child: Text(
              marker.label,
              style: const TextStyle(
                color: Colors.white,
                fontSize: 11,
                fontWeight: FontWeight.bold,
              ),
            ),
          ),
        ],
      ),
    ),
  );
}),
          ],
        ),
      );
    },
  ),
),
                            Padding(
                              padding: const EdgeInsets.all(12),
                              child: Column(
                                children: [
                                  Text(
                                    videoName ?? '',
                                    overflow:
                                        TextOverflow.ellipsis,
                                    textAlign: TextAlign.center,
                                  ),
                                  const SizedBox(height: 4),
                                  Text(
                                    _formatFileSize(videoBytes),
                                    style: const TextStyle(
                                      color: Colors.white60,
                                      fontSize: 12,
                                    ),
                                  ),
                                ],
                              ),
                            ),
                          ],
                        )
                      : const SizedBox(
                          height: 230,
                          child: Center(
                            child: Column(
                              mainAxisAlignment:
                                  MainAxisAlignment.center,
                              children: [
                                Icon(
                                  Icons.video_library,
                                  size: 60,
                                  color: Color(0xFF00C2A8),
                                ),
                                SizedBox(height: 15),
                                Text(
                                  '動画を読み込んでください',
                                  style: TextStyle(fontSize: 18),
                                ),
                                SizedBox(height: 8),
                                Text(
                                  '走行動画を選択して分析を始めます',
                                  style: TextStyle(
                                    color: Colors.white60,
                                  ),
                                ),
                              ],
                            ),
                          ),
                        ),
            ),

            const SizedBox(height: 12),

            // 読み込み状況
            Text(
              statusMessage,
              style: TextStyle(
                color: loadError != null
                    ? Colors.redAccent
                    : const Color(0xFF00C2A8),
                fontSize: 13,
              ),
            ),

            // エラー詳細
            if (loadError != null) ...[
              const SizedBox(height: 10),
              Container(
                width: double.infinity,
                padding: const EdgeInsets.all(12),
                decoration: BoxDecoration(
                  color: Colors.red.withValues(alpha: 0.12),
                  borderRadius: BorderRadius.circular(10),
                  border: Border.all(
                    color: Colors.redAccent,
                  ),
                ),
                child: Text(
                  loadError!,
                  style: const TextStyle(
                    color: Colors.redAccent,
                  ),
                ),
              ),
            ],
Builder(
  builder: (context) {
    final kneeAngle = _currentKneeAngle;

    return Container(
      width: double.infinity,
      padding: const EdgeInsets.all(16),
      decoration: BoxDecoration(
        color: const Color(0xFF1B2833),
        borderRadius: BorderRadius.circular(12),
        border: Border.all(
          color: const Color(0xFF00C2A8),
        ),
      ),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          const Text(
            'KNEE JOINT ANGLE',
            style: TextStyle(
              color: Color(0xFF00C2A8),
              fontSize: 12,
              fontWeight: FontWeight.bold,
            ),
          ),
          const SizedBox(height: 8),
          Text(
            kneeAngle == null
                ? '3点を配置すると角度が表示されます'
                : '${kneeAngle.toStringAsFixed(1)}°',
            style: const TextStyle(
              color: Colors.white,
              fontSize: 28,
              fontWeight: FontWeight.bold,
            ),
          ),
          const SizedBox(height: 6),
          const Text(
            '動画を一時停止し、同じフレームに股関節・膝関節・足関節を配置してください。',
            style: TextStyle(
              color: Colors.white70,
              fontSize: 12,
            ),
          ),
                  const SizedBox(height: 16),

          SizedBox(
            width: double.infinity,
            child: ElevatedButton.icon(
              onPressed: kneeAngle == null
                  ? null
                  : _recordKneeAngle,
              icon: const Icon(Icons.save_alt),
              label: const Text('このフレームの角度を記録'),
              style: ElevatedButton.styleFrom(
                backgroundColor: const Color(0xFF00C2A8),
                foregroundColor: Colors.white,
                disabledBackgroundColor: Colors.grey.shade700,
              ),
            ),
          ),
                 const SizedBox(height: 20),

          const Divider(color: Colors.white24),

          const Align(
            alignment: Alignment.centerLeft,
            child: Text(
              'ANGLE RECORDS',
              style: TextStyle(
                color: Color(0xFF00C2A8),
                fontSize: 13,
                fontWeight: FontWeight.bold,
              ),
            ),
          ),

          const SizedBox(height: 10),

          if (_kneeAngleRecords.isEmpty)
            const Text(
              'まだ角度が記録されていません',
              style: TextStyle(
                color: Colors.white54,
                fontSize: 12,
              ),
            )
          else
            ..._kneeAngleRecords.map((record) {
              return Container(
                margin: const EdgeInsets.only(bottom: 8),
                padding: const EdgeInsets.all(12),
                decoration: BoxDecoration(
                  color: const Color(0xFF101820),
                  borderRadius: BorderRadius.circular(8),
                ),
                child: Row(
                  mainAxisAlignment:
                      MainAxisAlignment.spaceBetween,
                  children: [
                    Text(
                      '${(record.timestamp.inMilliseconds / 1000).toStringAsFixed(2)} 秒',
                      style: const TextStyle(
                        color: Colors.white70,
                      ),
                    ),
                    Text(
                      '${record.angle.toStringAsFixed(1)}°',
                      style: const TextStyle(
                        color: Color(0xFF00C2A8),
                        fontSize: 17,
                        fontWeight: FontWeight.bold,
                      ),
                    ),
                  ],
                ),
              );
            }),
        ],
      ),
    );
  },
),

const SizedBox(height: 20),
// --------------------------------------------------
// 関節選択メニュー
// --------------------------------------------------

const Text(
  '配置する関節を選択',
  style: TextStyle(
    color: Color(0xFF00C2A8),
    fontWeight: FontWeight.bold,
    fontSize: 14,
  ),
),

const SizedBox(height: 8),

Container(
  width: double.infinity,
  padding: const EdgeInsets.symmetric(horizontal: 14),
  decoration: BoxDecoration(
    color: const Color(0xFF1B2833),
    borderRadius: BorderRadius.circular(10),
    border: Border.all(
      color: const Color(0xFF00C2A8),
    ),
  ),
  child: DropdownButtonHideUnderline(
    child: DropdownButton<String>(
      value: _selectedJointLabel,
      isExpanded: true,
      dropdownColor: const Color(0xFF1B2833),
      style: const TextStyle(
        color: Colors.white,
        fontSize: 15,
      ),
      items: const [
        DropdownMenuItem(
          value: '股関節',
          child: Text('股関節'),
        ),
        DropdownMenuItem(
          value: '膝関節',
          child: Text('膝関節'),
        ),
        DropdownMenuItem(
          value: '足関節',
          child: Text('足関節'),
        ),
        DropdownMenuItem(
          value: '肩関節',
          child: Text('肩関節'),
        ),
        DropdownMenuItem(
          value: '肘関節',
          child: Text('肘関節'),
        ),
        DropdownMenuItem(
          value: '手首',
          child: Text('手首'),
        ),
        DropdownMenuItem(
          value: '頭部',
          child: Text('頭部'),
        ),
        DropdownMenuItem(
          value: '骨盤',
          child: Text('骨盤'),
        ),
      ],
      onChanged: (value) {
        if (value == null) return;

        setState(() {
          _selectedJointLabel = value;
        });
      },
    ),
  ),
),

const SizedBox(height: 20),
            // 動画選択ボタン
            SizedBox(
              width: double.infinity,
              child: ElevatedButton.icon(
                onPressed: isLoading ? null : selectVideo,
                icon: const Icon(Icons.upload_file),
                label: Text(
                  isLoading
                      ? '読み込み中...'
                      : '動画を選択する',
                ),
                style: ElevatedButton.styleFrom(
                  backgroundColor: const Color(0xFF00C2A8),
                  foregroundColor: Colors.black,
                  padding: const EdgeInsets.all(18),
                ),
              ),
            ),

            const SizedBox(height: 25),

            const Text(
              'PLAYBACK CONTROLS',
              style: TextStyle(
                color: Color(0xFF00C2A8),
                fontWeight: FontWeight.bold,
                letterSpacing: 1.5,
              ),
            ),

            const SizedBox(height: 12),

            if (hasVideo) ...[
              VideoProgressIndicator(
                video,
                allowScrubbing: true,
                colors: const VideoProgressColors(
                  playedColor: Color(0xFF00C2A8),
                  bufferedColor: Colors.white38,
                  backgroundColor: Colors.white12,
                ),
              ),

              const SizedBox(height: 12),

              Row(
                mainAxisAlignment:
                    MainAxisAlignment.spaceEvenly,
                children: [
                  IconButton(
                    onPressed: () => moveFrame(-1),
                    icon: const Icon(Icons.skip_previous),
                    tooltip: '約1フレーム戻る',
                  ),

                  IconButton(
                    onPressed: togglePlayback,
                    icon: Icon(
                      video.value.isPlaying
                          ? Icons.pause_circle
                          : Icons.play_circle,
                    ),
                    iconSize: 48,
                  ),

                  IconButton(
                    onPressed: () => moveFrame(1),
                    icon: const Icon(Icons.skip_next),
                    tooltip: '約1フレーム進む',
                  ),

                  ElevatedButton(
                    onPressed: changeSpeed,
                    child: Text(
                      '${playbackSpeed.toStringAsFixed(1)}x',
                    ),
                  ),
                ],
              ),

              Center(
                child: Text(
                  '${_formatDuration(video.value.position)} / '
                  '${_formatDuration(video.value.duration)}',
                  style: const TextStyle(
                    color: Colors.white70,
                  ),
                ),
              ),

              const SizedBox(height: 8),

              const Center(
                child: Text(
                  'コマ送り間隔：約21.5fpsを基準とした目安',
                  style: TextStyle(
                    color: Colors.white54,
                    fontSize: 11,
                  ),
                ),
              ),
            ] else
              const Text(
                '動画を読み込むと操作できるようになります。',
                style: TextStyle(color: Colors.white60),
              ),

            const SizedBox(height: 25),

            const Text(
              'ANALYSIS TOOLS',
              style: TextStyle(
                color: Color(0xFF00C2A8),
                fontWeight: FontWeight.bold,
                letterSpacing: 1.5,
              ),
            ),

            const SizedBox(height: 12),

            const Card(
              color: Color(0xFF1B2B36),
              child: ListTile(
                leading: Icon(
                  Icons.accessibility_new,
                  color: Color(0xFF00C2A8),
                ),
                title: Text('骨格検出'),
                subtitle: Text('次の開発段階で実装予定'),
              ),
            ),

            const SizedBox(height: 15),

            const Text(
              '※ 動画の再生可否は、拡張子だけでなく内部のコーデックやEdgeの対応状況にも左右されます。',
              style: TextStyle(
                color: Colors.white54,
                fontSize: 12,
              ),
            ),
          ],
        ),
      ),
    );
  }
}
