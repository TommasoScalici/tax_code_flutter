// GENERATED CODE - DO NOT MODIFY BY HAND

part of 'contact.dart';

// **************************************************************************
// TypeAdapterGenerator
// **************************************************************************

class ContactAdapter extends TypeAdapter<Contact> {
  @override
  final typeId = 0;

  @override
  Contact read(BinaryReader reader) {
    final numOfFields = reader.readByte();
    dynamic field0,
        field1,
        field2,
        field3,
        field4,
        field5,
        field6,
        field7,
        field8,
        field9;
    for (var i = 0; i < numOfFields; i++) {
      switch (reader.readByte()) {
        case 0:
          field0 = reader.read();
        case 1:
          field1 = reader.read();
        case 2:
          field2 = reader.read();
        case 3:
          field3 = reader.read();
        case 4:
          field4 = reader.read();
        case 5:
          field5 = reader.read();
        case 6:
          field6 = reader.read();
        case 7:
          field7 = reader.read();
        case 8:
          field8 = reader.read();
        case 9:
          field9 = reader.read();
        default:
          reader.read();
      }
    }
    return Contact(
      id: field0 as String,
      firstName: field1 as String,
      lastName: field2 as String,
      gender: field3 as String,
      taxCode: field4 as String,
      birthPlace: field5 as Birthplace,
      birthDate: field6 as DateTime,
      listIndex: (field7 as num).toInt(),
      updatedAt: field8 as DateTime?,
      isMe: field9 == null ? false : field9 as bool,
    );
  }

  @override
  void write(BinaryWriter writer, Contact obj) {
    writer
      ..writeByte(10)
      ..writeByte(0)
      ..write(obj.id)
      ..writeByte(1)
      ..write(obj.firstName)
      ..writeByte(2)
      ..write(obj.lastName)
      ..writeByte(3)
      ..write(obj.gender)
      ..writeByte(4)
      ..write(obj.taxCode)
      ..writeByte(5)
      ..write(obj.birthPlace)
      ..writeByte(6)
      ..write(obj.birthDate)
      ..writeByte(7)
      ..write(obj.listIndex)
      ..writeByte(8)
      ..write(obj.updatedAt)
      ..writeByte(9)
      ..write(obj.isMe);
  }

  @override
  int get hashCode => typeId.hashCode;

  @override
  bool operator ==(Object other) =>
      identical(this, other) ||
      other is ContactAdapter &&
          runtimeType == other.runtimeType &&
          typeId == other.typeId;
}

// **************************************************************************
// JsonSerializableGenerator
// **************************************************************************

Contact _$ContactFromJson(Map<String, dynamic> json) => Contact(
  id: json['id'] as String,
  firstName: json['firstName'] as String,
  lastName: json['lastName'] as String,
  gender: json['gender'] as String,
  taxCode: json['taxCode'] as String,
  birthPlace: Birthplace.fromJson(json['birthPlace'] as Map<String, dynamic>),
  birthDate: const TimestampConverter().fromJson(
    json['birthDate'] as Timestamp,
  ),
  listIndex: (json['listIndex'] as num).toInt(),
  updatedAt: json['updatedAt'] == null
      ? null
      : DateTime.parse(json['updatedAt'] as String),
  isMe: json['isMe'] as bool? ?? false,
);

Map<String, dynamic> _$ContactToJson(Contact instance) => <String, dynamic>{
  'id': instance.id,
  'firstName': instance.firstName,
  'lastName': instance.lastName,
  'gender': instance.gender,
  'taxCode': instance.taxCode,
  'birthPlace': instance.birthPlace.toJson(),
  'birthDate': const TimestampConverter().toJson(instance.birthDate),
  'listIndex': instance.listIndex,
  'updatedAt': instance.updatedAt?.toIso8601String(),
  'isMe': instance.isMe,
};
