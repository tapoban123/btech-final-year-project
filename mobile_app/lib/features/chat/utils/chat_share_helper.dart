import 'package:flutter/material.dart';
import 'package:share_plus/share_plus.dart';

import '../repository/models/chat_message.dart';

/// Formats and shares [ChatMessage] responses via [SharePlus].
class ChatShareHelper {
  ChatShareHelper._();

  /// Builds readable plain-text share content from an AI [message],
  /// appending structured synthesis points and source references/URLs if present.
  static String formatMessageForShare(ChatMessage message) {
    final buffer = StringBuffer();
    final mainContent = message.content.trim();
    if (mainContent.isNotEmpty) {
      buffer.write(mainContent);
    }

    if (message.synthesisPoints.isNotEmpty) {
      if (buffer.isNotEmpty) {
        buffer.writeln();
        buffer.writeln();
      }
      for (var i = 0; i < message.synthesisPoints.length; i++) {
        final point = message.synthesisPoints[i];
        if (i > 0) buffer.writeln();
        buffer.write('${point.number}. ${point.title}: ${point.description}');
      }
    }

    if (message.citations.isNotEmpty) {
      if (buffer.isNotEmpty) {
        buffer.writeln();
        buffer.writeln();
      }
      buffer.write('Sources:');
      for (final citation in message.citations) {
        buffer.writeln();
        buffer.write('• ${citation.title}');
        if (citation.reference.isNotEmpty) {
          buffer.write(' (${citation.reference})');
        }
        final shareUrl = _resolvedShareUrl(citation);
        if (shareUrl != null) {
          buffer.write(' — $shareUrl');
        }
      }
    }

    return buffer.toString().trim();
  }

  static String? _resolvedShareUrl(CitationItem citation) {
    final primary = citation.url?.trim();
    if (primary != null && primary.isNotEmpty) return primary;
    final transcript = citation.transcriptionUrl?.trim();
    if (transcript != null && transcript.isNotEmpty) return transcript;
    return null;
  }

  /// Computes the anchor [Rect] for iPad/macOS popover positioning.
  static Rect? computeShareOrigin(BuildContext context) {
    final renderObject = context.findRenderObject();
    if (renderObject is RenderBox && renderObject.hasSize) {
      return renderObject.localToGlobal(Offset.zero) & renderObject.size;
    }
    return null;
  }

  /// Opens the native OS share sheet for [message].
  static Future<ShareResult> shareMessage(
    ChatMessage message, {
    Rect? sharePositionOrigin,
    SharePlus? sharePlus,
  }) async {
    final text = formatMessageForShare(message);
    if (text.isEmpty) {
      return ShareResult.unavailable;
    }

    final client = sharePlus ?? SharePlus.instance;
    return client.share(
      ShareParams(
        text: text,
        subject: 'OmniDoc AI Response',
        sharePositionOrigin: sharePositionOrigin,
      ),
    );
  }
}
