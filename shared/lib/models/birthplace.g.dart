// GENERATED CODE - DO NOT MODIFY BY HAND

part of 'birthplace.dart';

// **************************************************************************
// TypeAdapterGenerator
// **************************************************************************

class BirthplaceAdapter extends TypeAdapter<Birthplace> {
  @override
  final typeId = 1;

  @override
  Birthplace read(BinaryReader reader) {
    final numOfFields = reader.readByte();
    dynamic field0, field1, field2;
    for (var i = 0; i < numOfFields; i++) {
      switch (reader.readByte()) {
        case 0:
          field0 = reader.read();
        case 1:
          field1 = reader.read();
        case 2:
          field2 = reader.read();
        default:
          reader.read();
      }
    }
    return Birthplace(
      name: field0 as String,
      state: field1 as String,
      code: field2 == null ? '' : field2 as String,
    );
  }

  @override
  void write(BinaryWriter writer, Birthplace obj) {
    writer
      ..writeByte(3)
      ..writeByte(0)
      ..write(obj.name)
      ..writeByte(1)
      ..write(obj.state)
      ..writeByte(2)
      ..write(obj.code);
  }

  @override
  int get hashCode => typeId.hashCode;

  @override
  bool operator ==(Object other) =>
      identical(this, other) ||
      other is BirthplaceAdapter &&
          runtimeType == other.runtimeType &&
          typeId == other.typeId;
}

// **************************************************************************
// JsonSerializableGenerator
// **************************************************************************

Birthplace _$BirthplaceFromJson(Map<String, dynamic> json) => Birthplace(
  name: json['name'] as String,
  state: json['state'] as String,
  code: json['code'] as String? ?? '',
  normalizedName: json['normalizedName'] as String?,
  normalizedState: json['normalizedState'] as String?,
  normalizedFull: json['normalizedFull'] as String?,
  nameWords: (json['nameWords'] as List<dynamic>?)
      ?.map((e) => e as String)
      .toList(),
);

Map<String, dynamic> _$BirthplaceToJson(Birthplace instance) =>
    <String, dynamic>{
      'name': instance.name,
      'state': instance.state,
      'code': instance.code,
    };
