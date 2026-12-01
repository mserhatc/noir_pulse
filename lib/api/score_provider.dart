import 'dart:convert';

import 'package:crypto/crypto.dart';
import 'package:dio/dio.dart';

import '../utils/game_utils.dart';
import 'api.dart';
import 'api_names.dart';

class ScoreProvider {
  /// Sunucudaki oyun türü (Noir Pulse için ayrı type değeri).
  static const int gameType = 4;

  final Dio _dio = Dio(
    BaseOptions(
      baseUrl: Api.host,
      headers: Api.headers,
      connectTimeout: const Duration(seconds: 15),
      receiveTimeout: const Duration(seconds: 15),
      sendTimeout: const Duration(seconds: 15),
    ),
  );

  /// Skor gönderme fonksiyonu
  Future<Response> postSendScore({
    String? name,
    String? language,
    int? score,
  }) async {
    final uuid = await GameUtils.initializeDeviceUuid();
    final lang = (language != null && language.isNotEmpty)
        ? language
        : GameUtils.getDefaultLanguageCode();

    final md5Data = md5
        .convert(
          utf8.encode(
            '${uuid}8A${lang}27${name ?? ''}43${score ?? 0}00',
          ),
        )
        .toString();

    return _dio.post(
      ApiNames.sendScore,
      data: FormData.fromMap({
        'uuid': uuid,
        'name': name,
        'language': lang,
        'score': score,
        'data': md5Data,
        'type': gameType,
      }),
    );
  }

  /// Yüksek skorları getirme fonksiyonu
  Future<Response> postHighScores({required int score}) async {
    final uuid = await GameUtils.initializeDeviceUuid();

    return _dio.post(
      ApiNames.highScores,
      data: FormData.fromMap({
        'score': score.toString(),
        'uuid': uuid,
        'type': gameType,
      }),
    );
  }

  /// Kayıtlı en yüksek skoru API'ye senkronize eder.
  Future<void> sendScoreToApi({bool force = false}) async {
    final bestScore = await GameUtils.getBestScore();
    final lastSentScore = await GameUtils.getLastSentScore();

    if (force || bestScore > lastSentScore) {
      final name = await GameUtils.getUserName();

      if (name != null && name.isNotEmpty) {
        try {
          final response = await postSendScore(
            name: name,
            language: GameUtils.getDefaultLanguageCode(),
            score: bestScore,
          );
          if (response.statusCode == 200) {
            await GameUtils.saveLastSentScore(bestScore);
          }
        } catch (_) {
          // İnternet yokken veya sunucu erişilemezken oyunu engelleme.
        }
      }
    }
  }

  /// Sunucudan sıralama listesini çeker ve oyuncunun kendi skorunu işaretler.
  Future<List<dynamic>> getHighScoresFromApi() async {
    try {
      final bestScore = await GameUtils.getBestScore();
      final response = await postHighScores(score: bestScore);

      if (response.statusCode == 200) {
        dynamic responseData = response.data;
        if (responseData is String) {
          try {
            responseData = jsonDecode(responseData);
          } catch (_) {}
        }

        List<dynamic> allScores = [];
        if (responseData is List) {
          allScores = responseData;
        } else if (responseData is Map) {
          allScores =
              responseData['data'] ??
              responseData['scores'] ??
              responseData['list'] ??
              responseData['results'] ??
              [];
        }

        final myUuid = await GameUtils.getDeviceUuid();
        for (final item in allScores) {
          if (item is Map && item['uuid'] == myUuid) {
            item['isMe'] = true;
          }
        }
        return allScores;
      }
    } catch (_) {}
    return [];
  }
}
