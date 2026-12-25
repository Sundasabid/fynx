import 'package:freezed_annotation/freezed_annotation.dart';

import '../../domain/entities/receipt.dart';

part 'receipt_dto.freezed.dart';
part 'receipt_dto.g.dart';

/// A receipt as the API sends and receives it.
@freezed
abstract class ReceiptDto with _$ReceiptDto {
  const factory ReceiptDto({
    required String id,

    /// Where the image lives.
    ///
    /// Today this is still a device-local file path, which is audit H10: a
    /// reinstall, a cache clear or a new phone leaves the row pointing at
    /// nothing. It becomes a durable URL once `POST /receipts/images`
    /// exists on the backend; the field does not change shape when it does.
    required String imagePath,
    required String merchantName,

    /// The receipt total, in paise.
    required int amountMinor,
    required String category,

    /// UTC: the date on the receipt, not when it was scanned.
    required DateTime dateTime,
  }) = _ReceiptDto;

  const ReceiptDto._();

  factory ReceiptDto.fromJson(Map<String, dynamic> json) =>
      _$ReceiptDtoFromJson(json);

  ReceiptEntity toEntity() => ReceiptEntity(
    id: id,
    imagePath: imagePath,
    merchantName: merchantName,
    amountMinor: amountMinor,
    category: category,
    dateTime: dateTime.toUtc(),
  );

  factory ReceiptDto.fromEntity(ReceiptEntity entity) => ReceiptDto(
    id: entity.id,
    imagePath: entity.imagePath,
    merchantName: entity.merchantName,
    amountMinor: entity.amountMinor,
    category: entity.category,
    dateTime: entity.dateTime.toUtc(),
  );
}
