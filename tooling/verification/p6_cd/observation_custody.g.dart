// GENERATED CODE - DO NOT MODIFY BY HAND

part of 'observation_custody.dart';

// **************************************************************************
// IsarCollectionGenerator
// **************************************************************************

// coverage:ignore-file
// ignore_for_file: duplicate_ignore, non_constant_identifier_names, constant_identifier_names, invalid_use_of_protected_member, unnecessary_cast, prefer_const_constructors, lines_longer_than_80_chars, require_trailing_commas, inference_failure_on_function_invocation, unnecessary_parenthesis, unnecessary_raw_strings, unnecessary_null_checks, join_return_with_assignment, prefer_final_locals, avoid_js_rounded_ints, avoid_positional_boolean_parameters, always_specify_types

extension GetReviewGpsObservationCollection on Isar {
  IsarCollection<ReviewGpsObservation> get reviewGpsObservations =>
      this.collection();
}

const ReviewGpsObservationSchema = CollectionSchema(
  name: r'ReviewGpsObservation',
  id: -603212519484721827,
  properties: {
    r'admission': PropertySchema(
      id: 0,
      name: r'admission',
      type: IsarType.string,
    ),
    r'clockBasis': PropertySchema(
      id: 1,
      name: r'clockBasis',
      type: IsarType.string,
    ),
    r'eventId': PropertySchema(
      id: 2,
      name: r'eventId',
      type: IsarType.string,
    ),
    r'localRawId': PropertySchema(
      id: 3,
      name: r'localRawId',
      type: IsarType.long,
    ),
    r'ownerId': PropertySchema(
      id: 4,
      name: r'ownerId',
      type: IsarType.string,
    ),
    r'receivedAt': PropertySchema(
      id: 5,
      name: r'receivedAt',
      type: IsarType.dateTime,
    ),
    r'recovery': PropertySchema(
      id: 6,
      name: r'recovery',
      type: IsarType.bool,
    ),
    r'remoteRawId': PropertySchema(
      id: 7,
      name: r'remoteRawId',
      type: IsarType.string,
    ),
    r'workoutId': PropertySchema(
      id: 8,
      name: r'workoutId',
      type: IsarType.string,
    )
  },
  estimateSize: _reviewGpsObservationEstimateSize,
  serialize: _reviewGpsObservationSerialize,
  deserialize: _reviewGpsObservationDeserialize,
  deserializeProp: _reviewGpsObservationDeserializeProp,
  idName: r'id',
  indexes: {
    r'eventId': IndexSchema(
      id: -2707901133518603130,
      name: r'eventId',
      unique: true,
      replace: false,
      properties: [
        IndexPropertySchema(
          name: r'eventId',
          type: IndexType.hash,
          caseSensitive: true,
        )
      ],
    ),
    r'ownerId': IndexSchema(
      id: -7594796109721319539,
      name: r'ownerId',
      unique: false,
      replace: false,
      properties: [
        IndexPropertySchema(
          name: r'ownerId',
          type: IndexType.hash,
          caseSensitive: true,
        )
      ],
    )
  },
  links: {},
  embeddedSchemas: {},
  getId: _reviewGpsObservationGetId,
  getLinks: _reviewGpsObservationGetLinks,
  attach: _reviewGpsObservationAttach,
  version: '3.1.0+1',
);

int _reviewGpsObservationEstimateSize(
  ReviewGpsObservation object,
  List<int> offsets,
  Map<Type, List<int>> allOffsets,
) {
  var bytesCount = offsets.last;
  bytesCount += 3 + object.admission.length * 3;
  bytesCount += 3 + object.clockBasis.length * 3;
  bytesCount += 3 + object.eventId.length * 3;
  bytesCount += 3 + object.ownerId.length * 3;
  {
    final value = object.remoteRawId;
    if (value != null) {
      bytesCount += 3 + value.length * 3;
    }
  }
  bytesCount += 3 + object.workoutId.length * 3;
  return bytesCount;
}

void _reviewGpsObservationSerialize(
  ReviewGpsObservation object,
  IsarWriter writer,
  List<int> offsets,
  Map<Type, List<int>> allOffsets,
) {
  writer.writeString(offsets[0], object.admission);
  writer.writeString(offsets[1], object.clockBasis);
  writer.writeString(offsets[2], object.eventId);
  writer.writeLong(offsets[3], object.localRawId);
  writer.writeString(offsets[4], object.ownerId);
  writer.writeDateTime(offsets[5], object.receivedAt);
  writer.writeBool(offsets[6], object.recovery);
  writer.writeString(offsets[7], object.remoteRawId);
  writer.writeString(offsets[8], object.workoutId);
}

ReviewGpsObservation _reviewGpsObservationDeserialize(
  Id id,
  IsarReader reader,
  List<int> offsets,
  Map<Type, List<int>> allOffsets,
) {
  final object = ReviewGpsObservation();
  object.admission = reader.readString(offsets[0]);
  object.clockBasis = reader.readString(offsets[1]);
  object.eventId = reader.readString(offsets[2]);
  object.id = id;
  object.localRawId = reader.readLong(offsets[3]);
  object.ownerId = reader.readString(offsets[4]);
  object.receivedAt = reader.readDateTimeOrNull(offsets[5]);
  object.recovery = reader.readBool(offsets[6]);
  object.remoteRawId = reader.readStringOrNull(offsets[7]);
  object.workoutId = reader.readString(offsets[8]);
  return object;
}

P _reviewGpsObservationDeserializeProp<P>(
  IsarReader reader,
  int propertyId,
  int offset,
  Map<Type, List<int>> allOffsets,
) {
  switch (propertyId) {
    case 0:
      return (reader.readString(offset)) as P;
    case 1:
      return (reader.readString(offset)) as P;
    case 2:
      return (reader.readString(offset)) as P;
    case 3:
      return (reader.readLong(offset)) as P;
    case 4:
      return (reader.readString(offset)) as P;
    case 5:
      return (reader.readDateTimeOrNull(offset)) as P;
    case 6:
      return (reader.readBool(offset)) as P;
    case 7:
      return (reader.readStringOrNull(offset)) as P;
    case 8:
      return (reader.readString(offset)) as P;
    default:
      throw IsarError('Unknown property with id $propertyId');
  }
}

Id _reviewGpsObservationGetId(ReviewGpsObservation object) {
  return object.id;
}

List<IsarLinkBase<dynamic>> _reviewGpsObservationGetLinks(
    ReviewGpsObservation object) {
  return [];
}

void _reviewGpsObservationAttach(
    IsarCollection<dynamic> col, Id id, ReviewGpsObservation object) {
  object.id = id;
}

extension ReviewGpsObservationByIndex on IsarCollection<ReviewGpsObservation> {
  Future<ReviewGpsObservation?> getByEventId(String eventId) {
    return getByIndex(r'eventId', [eventId]);
  }

  ReviewGpsObservation? getByEventIdSync(String eventId) {
    return getByIndexSync(r'eventId', [eventId]);
  }

  Future<bool> deleteByEventId(String eventId) {
    return deleteByIndex(r'eventId', [eventId]);
  }

  bool deleteByEventIdSync(String eventId) {
    return deleteByIndexSync(r'eventId', [eventId]);
  }

  Future<List<ReviewGpsObservation?>> getAllByEventId(
      List<String> eventIdValues) {
    final values = eventIdValues.map((e) => [e]).toList();
    return getAllByIndex(r'eventId', values);
  }

  List<ReviewGpsObservation?> getAllByEventIdSync(List<String> eventIdValues) {
    final values = eventIdValues.map((e) => [e]).toList();
    return getAllByIndexSync(r'eventId', values);
  }

  Future<int> deleteAllByEventId(List<String> eventIdValues) {
    final values = eventIdValues.map((e) => [e]).toList();
    return deleteAllByIndex(r'eventId', values);
  }

  int deleteAllByEventIdSync(List<String> eventIdValues) {
    final values = eventIdValues.map((e) => [e]).toList();
    return deleteAllByIndexSync(r'eventId', values);
  }

  Future<Id> putByEventId(ReviewGpsObservation object) {
    return putByIndex(r'eventId', object);
  }

  Id putByEventIdSync(ReviewGpsObservation object, {bool saveLinks = true}) {
    return putByIndexSync(r'eventId', object, saveLinks: saveLinks);
  }

  Future<List<Id>> putAllByEventId(List<ReviewGpsObservation> objects) {
    return putAllByIndex(r'eventId', objects);
  }

  List<Id> putAllByEventIdSync(List<ReviewGpsObservation> objects,
      {bool saveLinks = true}) {
    return putAllByIndexSync(r'eventId', objects, saveLinks: saveLinks);
  }
}

extension ReviewGpsObservationQueryWhereSort
    on QueryBuilder<ReviewGpsObservation, ReviewGpsObservation, QWhere> {
  QueryBuilder<ReviewGpsObservation, ReviewGpsObservation, QAfterWhere>
      anyId() {
    return QueryBuilder.apply(this, (query) {
      return query.addWhereClause(const IdWhereClause.any());
    });
  }
}

extension ReviewGpsObservationQueryWhere
    on QueryBuilder<ReviewGpsObservation, ReviewGpsObservation, QWhereClause> {
  QueryBuilder<ReviewGpsObservation, ReviewGpsObservation, QAfterWhereClause>
      idEqualTo(Id id) {
    return QueryBuilder.apply(this, (query) {
      return query.addWhereClause(IdWhereClause.between(
        lower: id,
        upper: id,
      ));
    });
  }

  QueryBuilder<ReviewGpsObservation, ReviewGpsObservation, QAfterWhereClause>
      idNotEqualTo(Id id) {
    return QueryBuilder.apply(this, (query) {
      if (query.whereSort == Sort.asc) {
        return query
            .addWhereClause(
              IdWhereClause.lessThan(upper: id, includeUpper: false),
            )
            .addWhereClause(
              IdWhereClause.greaterThan(lower: id, includeLower: false),
            );
      } else {
        return query
            .addWhereClause(
              IdWhereClause.greaterThan(lower: id, includeLower: false),
            )
            .addWhereClause(
              IdWhereClause.lessThan(upper: id, includeUpper: false),
            );
      }
    });
  }

  QueryBuilder<ReviewGpsObservation, ReviewGpsObservation, QAfterWhereClause>
      idGreaterThan(Id id, {bool include = false}) {
    return QueryBuilder.apply(this, (query) {
      return query.addWhereClause(
        IdWhereClause.greaterThan(lower: id, includeLower: include),
      );
    });
  }

  QueryBuilder<ReviewGpsObservation, ReviewGpsObservation, QAfterWhereClause>
      idLessThan(Id id, {bool include = false}) {
    return QueryBuilder.apply(this, (query) {
      return query.addWhereClause(
        IdWhereClause.lessThan(upper: id, includeUpper: include),
      );
    });
  }

  QueryBuilder<ReviewGpsObservation, ReviewGpsObservation, QAfterWhereClause>
      idBetween(
    Id lowerId,
    Id upperId, {
    bool includeLower = true,
    bool includeUpper = true,
  }) {
    return QueryBuilder.apply(this, (query) {
      return query.addWhereClause(IdWhereClause.between(
        lower: lowerId,
        includeLower: includeLower,
        upper: upperId,
        includeUpper: includeUpper,
      ));
    });
  }

  QueryBuilder<ReviewGpsObservation, ReviewGpsObservation, QAfterWhereClause>
      eventIdEqualTo(String eventId) {
    return QueryBuilder.apply(this, (query) {
      return query.addWhereClause(IndexWhereClause.equalTo(
        indexName: r'eventId',
        value: [eventId],
      ));
    });
  }

  QueryBuilder<ReviewGpsObservation, ReviewGpsObservation, QAfterWhereClause>
      eventIdNotEqualTo(String eventId) {
    return QueryBuilder.apply(this, (query) {
      if (query.whereSort == Sort.asc) {
        return query
            .addWhereClause(IndexWhereClause.between(
              indexName: r'eventId',
              lower: [],
              upper: [eventId],
              includeUpper: false,
            ))
            .addWhereClause(IndexWhereClause.between(
              indexName: r'eventId',
              lower: [eventId],
              includeLower: false,
              upper: [],
            ));
      } else {
        return query
            .addWhereClause(IndexWhereClause.between(
              indexName: r'eventId',
              lower: [eventId],
              includeLower: false,
              upper: [],
            ))
            .addWhereClause(IndexWhereClause.between(
              indexName: r'eventId',
              lower: [],
              upper: [eventId],
              includeUpper: false,
            ));
      }
    });
  }

  QueryBuilder<ReviewGpsObservation, ReviewGpsObservation, QAfterWhereClause>
      ownerIdEqualTo(String ownerId) {
    return QueryBuilder.apply(this, (query) {
      return query.addWhereClause(IndexWhereClause.equalTo(
        indexName: r'ownerId',
        value: [ownerId],
      ));
    });
  }

  QueryBuilder<ReviewGpsObservation, ReviewGpsObservation, QAfterWhereClause>
      ownerIdNotEqualTo(String ownerId) {
    return QueryBuilder.apply(this, (query) {
      if (query.whereSort == Sort.asc) {
        return query
            .addWhereClause(IndexWhereClause.between(
              indexName: r'ownerId',
              lower: [],
              upper: [ownerId],
              includeUpper: false,
            ))
            .addWhereClause(IndexWhereClause.between(
              indexName: r'ownerId',
              lower: [ownerId],
              includeLower: false,
              upper: [],
            ));
      } else {
        return query
            .addWhereClause(IndexWhereClause.between(
              indexName: r'ownerId',
              lower: [ownerId],
              includeLower: false,
              upper: [],
            ))
            .addWhereClause(IndexWhereClause.between(
              indexName: r'ownerId',
              lower: [],
              upper: [ownerId],
              includeUpper: false,
            ));
      }
    });
  }
}

extension ReviewGpsObservationQueryFilter on QueryBuilder<ReviewGpsObservation,
    ReviewGpsObservation, QFilterCondition> {
  QueryBuilder<ReviewGpsObservation, ReviewGpsObservation,
      QAfterFilterCondition> admissionEqualTo(
    String value, {
    bool caseSensitive = true,
  }) {
    return QueryBuilder.apply(this, (query) {
      return query.addFilterCondition(FilterCondition.equalTo(
        property: r'admission',
        value: value,
        caseSensitive: caseSensitive,
      ));
    });
  }

  QueryBuilder<ReviewGpsObservation, ReviewGpsObservation,
      QAfterFilterCondition> admissionGreaterThan(
    String value, {
    bool include = false,
    bool caseSensitive = true,
  }) {
    return QueryBuilder.apply(this, (query) {
      return query.addFilterCondition(FilterCondition.greaterThan(
        include: include,
        property: r'admission',
        value: value,
        caseSensitive: caseSensitive,
      ));
    });
  }

  QueryBuilder<ReviewGpsObservation, ReviewGpsObservation,
      QAfterFilterCondition> admissionLessThan(
    String value, {
    bool include = false,
    bool caseSensitive = true,
  }) {
    return QueryBuilder.apply(this, (query) {
      return query.addFilterCondition(FilterCondition.lessThan(
        include: include,
        property: r'admission',
        value: value,
        caseSensitive: caseSensitive,
      ));
    });
  }

  QueryBuilder<ReviewGpsObservation, ReviewGpsObservation,
      QAfterFilterCondition> admissionBetween(
    String lower,
    String upper, {
    bool includeLower = true,
    bool includeUpper = true,
    bool caseSensitive = true,
  }) {
    return QueryBuilder.apply(this, (query) {
      return query.addFilterCondition(FilterCondition.between(
        property: r'admission',
        lower: lower,
        includeLower: includeLower,
        upper: upper,
        includeUpper: includeUpper,
        caseSensitive: caseSensitive,
      ));
    });
  }

  QueryBuilder<ReviewGpsObservation, ReviewGpsObservation,
      QAfterFilterCondition> admissionStartsWith(
    String value, {
    bool caseSensitive = true,
  }) {
    return QueryBuilder.apply(this, (query) {
      return query.addFilterCondition(FilterCondition.startsWith(
        property: r'admission',
        value: value,
        caseSensitive: caseSensitive,
      ));
    });
  }

  QueryBuilder<ReviewGpsObservation, ReviewGpsObservation,
      QAfterFilterCondition> admissionEndsWith(
    String value, {
    bool caseSensitive = true,
  }) {
    return QueryBuilder.apply(this, (query) {
      return query.addFilterCondition(FilterCondition.endsWith(
        property: r'admission',
        value: value,
        caseSensitive: caseSensitive,
      ));
    });
  }

  QueryBuilder<ReviewGpsObservation, ReviewGpsObservation,
          QAfterFilterCondition>
      admissionContains(String value, {bool caseSensitive = true}) {
    return QueryBuilder.apply(this, (query) {
      return query.addFilterCondition(FilterCondition.contains(
        property: r'admission',
        value: value,
        caseSensitive: caseSensitive,
      ));
    });
  }

  QueryBuilder<ReviewGpsObservation, ReviewGpsObservation,
          QAfterFilterCondition>
      admissionMatches(String pattern, {bool caseSensitive = true}) {
    return QueryBuilder.apply(this, (query) {
      return query.addFilterCondition(FilterCondition.matches(
        property: r'admission',
        wildcard: pattern,
        caseSensitive: caseSensitive,
      ));
    });
  }

  QueryBuilder<ReviewGpsObservation, ReviewGpsObservation,
      QAfterFilterCondition> admissionIsEmpty() {
    return QueryBuilder.apply(this, (query) {
      return query.addFilterCondition(FilterCondition.equalTo(
        property: r'admission',
        value: '',
      ));
    });
  }

  QueryBuilder<ReviewGpsObservation, ReviewGpsObservation,
      QAfterFilterCondition> admissionIsNotEmpty() {
    return QueryBuilder.apply(this, (query) {
      return query.addFilterCondition(FilterCondition.greaterThan(
        property: r'admission',
        value: '',
      ));
    });
  }

  QueryBuilder<ReviewGpsObservation, ReviewGpsObservation,
      QAfterFilterCondition> clockBasisEqualTo(
    String value, {
    bool caseSensitive = true,
  }) {
    return QueryBuilder.apply(this, (query) {
      return query.addFilterCondition(FilterCondition.equalTo(
        property: r'clockBasis',
        value: value,
        caseSensitive: caseSensitive,
      ));
    });
  }

  QueryBuilder<ReviewGpsObservation, ReviewGpsObservation,
      QAfterFilterCondition> clockBasisGreaterThan(
    String value, {
    bool include = false,
    bool caseSensitive = true,
  }) {
    return QueryBuilder.apply(this, (query) {
      return query.addFilterCondition(FilterCondition.greaterThan(
        include: include,
        property: r'clockBasis',
        value: value,
        caseSensitive: caseSensitive,
      ));
    });
  }

  QueryBuilder<ReviewGpsObservation, ReviewGpsObservation,
      QAfterFilterCondition> clockBasisLessThan(
    String value, {
    bool include = false,
    bool caseSensitive = true,
  }) {
    return QueryBuilder.apply(this, (query) {
      return query.addFilterCondition(FilterCondition.lessThan(
        include: include,
        property: r'clockBasis',
        value: value,
        caseSensitive: caseSensitive,
      ));
    });
  }

  QueryBuilder<ReviewGpsObservation, ReviewGpsObservation,
      QAfterFilterCondition> clockBasisBetween(
    String lower,
    String upper, {
    bool includeLower = true,
    bool includeUpper = true,
    bool caseSensitive = true,
  }) {
    return QueryBuilder.apply(this, (query) {
      return query.addFilterCondition(FilterCondition.between(
        property: r'clockBasis',
        lower: lower,
        includeLower: includeLower,
        upper: upper,
        includeUpper: includeUpper,
        caseSensitive: caseSensitive,
      ));
    });
  }

  QueryBuilder<ReviewGpsObservation, ReviewGpsObservation,
      QAfterFilterCondition> clockBasisStartsWith(
    String value, {
    bool caseSensitive = true,
  }) {
    return QueryBuilder.apply(this, (query) {
      return query.addFilterCondition(FilterCondition.startsWith(
        property: r'clockBasis',
        value: value,
        caseSensitive: caseSensitive,
      ));
    });
  }

  QueryBuilder<ReviewGpsObservation, ReviewGpsObservation,
      QAfterFilterCondition> clockBasisEndsWith(
    String value, {
    bool caseSensitive = true,
  }) {
    return QueryBuilder.apply(this, (query) {
      return query.addFilterCondition(FilterCondition.endsWith(
        property: r'clockBasis',
        value: value,
        caseSensitive: caseSensitive,
      ));
    });
  }

  QueryBuilder<ReviewGpsObservation, ReviewGpsObservation,
          QAfterFilterCondition>
      clockBasisContains(String value, {bool caseSensitive = true}) {
    return QueryBuilder.apply(this, (query) {
      return query.addFilterCondition(FilterCondition.contains(
        property: r'clockBasis',
        value: value,
        caseSensitive: caseSensitive,
      ));
    });
  }

  QueryBuilder<ReviewGpsObservation, ReviewGpsObservation,
          QAfterFilterCondition>
      clockBasisMatches(String pattern, {bool caseSensitive = true}) {
    return QueryBuilder.apply(this, (query) {
      return query.addFilterCondition(FilterCondition.matches(
        property: r'clockBasis',
        wildcard: pattern,
        caseSensitive: caseSensitive,
      ));
    });
  }

  QueryBuilder<ReviewGpsObservation, ReviewGpsObservation,
      QAfterFilterCondition> clockBasisIsEmpty() {
    return QueryBuilder.apply(this, (query) {
      return query.addFilterCondition(FilterCondition.equalTo(
        property: r'clockBasis',
        value: '',
      ));
    });
  }

  QueryBuilder<ReviewGpsObservation, ReviewGpsObservation,
      QAfterFilterCondition> clockBasisIsNotEmpty() {
    return QueryBuilder.apply(this, (query) {
      return query.addFilterCondition(FilterCondition.greaterThan(
        property: r'clockBasis',
        value: '',
      ));
    });
  }

  QueryBuilder<ReviewGpsObservation, ReviewGpsObservation,
      QAfterFilterCondition> eventIdEqualTo(
    String value, {
    bool caseSensitive = true,
  }) {
    return QueryBuilder.apply(this, (query) {
      return query.addFilterCondition(FilterCondition.equalTo(
        property: r'eventId',
        value: value,
        caseSensitive: caseSensitive,
      ));
    });
  }

  QueryBuilder<ReviewGpsObservation, ReviewGpsObservation,
      QAfterFilterCondition> eventIdGreaterThan(
    String value, {
    bool include = false,
    bool caseSensitive = true,
  }) {
    return QueryBuilder.apply(this, (query) {
      return query.addFilterCondition(FilterCondition.greaterThan(
        include: include,
        property: r'eventId',
        value: value,
        caseSensitive: caseSensitive,
      ));
    });
  }

  QueryBuilder<ReviewGpsObservation, ReviewGpsObservation,
      QAfterFilterCondition> eventIdLessThan(
    String value, {
    bool include = false,
    bool caseSensitive = true,
  }) {
    return QueryBuilder.apply(this, (query) {
      return query.addFilterCondition(FilterCondition.lessThan(
        include: include,
        property: r'eventId',
        value: value,
        caseSensitive: caseSensitive,
      ));
    });
  }

  QueryBuilder<ReviewGpsObservation, ReviewGpsObservation,
      QAfterFilterCondition> eventIdBetween(
    String lower,
    String upper, {
    bool includeLower = true,
    bool includeUpper = true,
    bool caseSensitive = true,
  }) {
    return QueryBuilder.apply(this, (query) {
      return query.addFilterCondition(FilterCondition.between(
        property: r'eventId',
        lower: lower,
        includeLower: includeLower,
        upper: upper,
        includeUpper: includeUpper,
        caseSensitive: caseSensitive,
      ));
    });
  }

  QueryBuilder<ReviewGpsObservation, ReviewGpsObservation,
      QAfterFilterCondition> eventIdStartsWith(
    String value, {
    bool caseSensitive = true,
  }) {
    return QueryBuilder.apply(this, (query) {
      return query.addFilterCondition(FilterCondition.startsWith(
        property: r'eventId',
        value: value,
        caseSensitive: caseSensitive,
      ));
    });
  }

  QueryBuilder<ReviewGpsObservation, ReviewGpsObservation,
      QAfterFilterCondition> eventIdEndsWith(
    String value, {
    bool caseSensitive = true,
  }) {
    return QueryBuilder.apply(this, (query) {
      return query.addFilterCondition(FilterCondition.endsWith(
        property: r'eventId',
        value: value,
        caseSensitive: caseSensitive,
      ));
    });
  }

  QueryBuilder<ReviewGpsObservation, ReviewGpsObservation,
          QAfterFilterCondition>
      eventIdContains(String value, {bool caseSensitive = true}) {
    return QueryBuilder.apply(this, (query) {
      return query.addFilterCondition(FilterCondition.contains(
        property: r'eventId',
        value: value,
        caseSensitive: caseSensitive,
      ));
    });
  }

  QueryBuilder<ReviewGpsObservation, ReviewGpsObservation,
          QAfterFilterCondition>
      eventIdMatches(String pattern, {bool caseSensitive = true}) {
    return QueryBuilder.apply(this, (query) {
      return query.addFilterCondition(FilterCondition.matches(
        property: r'eventId',
        wildcard: pattern,
        caseSensitive: caseSensitive,
      ));
    });
  }

  QueryBuilder<ReviewGpsObservation, ReviewGpsObservation,
      QAfterFilterCondition> eventIdIsEmpty() {
    return QueryBuilder.apply(this, (query) {
      return query.addFilterCondition(FilterCondition.equalTo(
        property: r'eventId',
        value: '',
      ));
    });
  }

  QueryBuilder<ReviewGpsObservation, ReviewGpsObservation,
      QAfterFilterCondition> eventIdIsNotEmpty() {
    return QueryBuilder.apply(this, (query) {
      return query.addFilterCondition(FilterCondition.greaterThan(
        property: r'eventId',
        value: '',
      ));
    });
  }

  QueryBuilder<ReviewGpsObservation, ReviewGpsObservation,
      QAfterFilterCondition> idEqualTo(Id value) {
    return QueryBuilder.apply(this, (query) {
      return query.addFilterCondition(FilterCondition.equalTo(
        property: r'id',
        value: value,
      ));
    });
  }

  QueryBuilder<ReviewGpsObservation, ReviewGpsObservation,
      QAfterFilterCondition> idGreaterThan(
    Id value, {
    bool include = false,
  }) {
    return QueryBuilder.apply(this, (query) {
      return query.addFilterCondition(FilterCondition.greaterThan(
        include: include,
        property: r'id',
        value: value,
      ));
    });
  }

  QueryBuilder<ReviewGpsObservation, ReviewGpsObservation,
      QAfterFilterCondition> idLessThan(
    Id value, {
    bool include = false,
  }) {
    return QueryBuilder.apply(this, (query) {
      return query.addFilterCondition(FilterCondition.lessThan(
        include: include,
        property: r'id',
        value: value,
      ));
    });
  }

  QueryBuilder<ReviewGpsObservation, ReviewGpsObservation,
      QAfterFilterCondition> idBetween(
    Id lower,
    Id upper, {
    bool includeLower = true,
    bool includeUpper = true,
  }) {
    return QueryBuilder.apply(this, (query) {
      return query.addFilterCondition(FilterCondition.between(
        property: r'id',
        lower: lower,
        includeLower: includeLower,
        upper: upper,
        includeUpper: includeUpper,
      ));
    });
  }

  QueryBuilder<ReviewGpsObservation, ReviewGpsObservation,
      QAfterFilterCondition> localRawIdEqualTo(int value) {
    return QueryBuilder.apply(this, (query) {
      return query.addFilterCondition(FilterCondition.equalTo(
        property: r'localRawId',
        value: value,
      ));
    });
  }

  QueryBuilder<ReviewGpsObservation, ReviewGpsObservation,
      QAfterFilterCondition> localRawIdGreaterThan(
    int value, {
    bool include = false,
  }) {
    return QueryBuilder.apply(this, (query) {
      return query.addFilterCondition(FilterCondition.greaterThan(
        include: include,
        property: r'localRawId',
        value: value,
      ));
    });
  }

  QueryBuilder<ReviewGpsObservation, ReviewGpsObservation,
      QAfterFilterCondition> localRawIdLessThan(
    int value, {
    bool include = false,
  }) {
    return QueryBuilder.apply(this, (query) {
      return query.addFilterCondition(FilterCondition.lessThan(
        include: include,
        property: r'localRawId',
        value: value,
      ));
    });
  }

  QueryBuilder<ReviewGpsObservation, ReviewGpsObservation,
      QAfterFilterCondition> localRawIdBetween(
    int lower,
    int upper, {
    bool includeLower = true,
    bool includeUpper = true,
  }) {
    return QueryBuilder.apply(this, (query) {
      return query.addFilterCondition(FilterCondition.between(
        property: r'localRawId',
        lower: lower,
        includeLower: includeLower,
        upper: upper,
        includeUpper: includeUpper,
      ));
    });
  }

  QueryBuilder<ReviewGpsObservation, ReviewGpsObservation,
      QAfterFilterCondition> ownerIdEqualTo(
    String value, {
    bool caseSensitive = true,
  }) {
    return QueryBuilder.apply(this, (query) {
      return query.addFilterCondition(FilterCondition.equalTo(
        property: r'ownerId',
        value: value,
        caseSensitive: caseSensitive,
      ));
    });
  }

  QueryBuilder<ReviewGpsObservation, ReviewGpsObservation,
      QAfterFilterCondition> ownerIdGreaterThan(
    String value, {
    bool include = false,
    bool caseSensitive = true,
  }) {
    return QueryBuilder.apply(this, (query) {
      return query.addFilterCondition(FilterCondition.greaterThan(
        include: include,
        property: r'ownerId',
        value: value,
        caseSensitive: caseSensitive,
      ));
    });
  }

  QueryBuilder<ReviewGpsObservation, ReviewGpsObservation,
      QAfterFilterCondition> ownerIdLessThan(
    String value, {
    bool include = false,
    bool caseSensitive = true,
  }) {
    return QueryBuilder.apply(this, (query) {
      return query.addFilterCondition(FilterCondition.lessThan(
        include: include,
        property: r'ownerId',
        value: value,
        caseSensitive: caseSensitive,
      ));
    });
  }

  QueryBuilder<ReviewGpsObservation, ReviewGpsObservation,
      QAfterFilterCondition> ownerIdBetween(
    String lower,
    String upper, {
    bool includeLower = true,
    bool includeUpper = true,
    bool caseSensitive = true,
  }) {
    return QueryBuilder.apply(this, (query) {
      return query.addFilterCondition(FilterCondition.between(
        property: r'ownerId',
        lower: lower,
        includeLower: includeLower,
        upper: upper,
        includeUpper: includeUpper,
        caseSensitive: caseSensitive,
      ));
    });
  }

  QueryBuilder<ReviewGpsObservation, ReviewGpsObservation,
      QAfterFilterCondition> ownerIdStartsWith(
    String value, {
    bool caseSensitive = true,
  }) {
    return QueryBuilder.apply(this, (query) {
      return query.addFilterCondition(FilterCondition.startsWith(
        property: r'ownerId',
        value: value,
        caseSensitive: caseSensitive,
      ));
    });
  }

  QueryBuilder<ReviewGpsObservation, ReviewGpsObservation,
      QAfterFilterCondition> ownerIdEndsWith(
    String value, {
    bool caseSensitive = true,
  }) {
    return QueryBuilder.apply(this, (query) {
      return query.addFilterCondition(FilterCondition.endsWith(
        property: r'ownerId',
        value: value,
        caseSensitive: caseSensitive,
      ));
    });
  }

  QueryBuilder<ReviewGpsObservation, ReviewGpsObservation,
          QAfterFilterCondition>
      ownerIdContains(String value, {bool caseSensitive = true}) {
    return QueryBuilder.apply(this, (query) {
      return query.addFilterCondition(FilterCondition.contains(
        property: r'ownerId',
        value: value,
        caseSensitive: caseSensitive,
      ));
    });
  }

  QueryBuilder<ReviewGpsObservation, ReviewGpsObservation,
          QAfterFilterCondition>
      ownerIdMatches(String pattern, {bool caseSensitive = true}) {
    return QueryBuilder.apply(this, (query) {
      return query.addFilterCondition(FilterCondition.matches(
        property: r'ownerId',
        wildcard: pattern,
        caseSensitive: caseSensitive,
      ));
    });
  }

  QueryBuilder<ReviewGpsObservation, ReviewGpsObservation,
      QAfterFilterCondition> ownerIdIsEmpty() {
    return QueryBuilder.apply(this, (query) {
      return query.addFilterCondition(FilterCondition.equalTo(
        property: r'ownerId',
        value: '',
      ));
    });
  }

  QueryBuilder<ReviewGpsObservation, ReviewGpsObservation,
      QAfterFilterCondition> ownerIdIsNotEmpty() {
    return QueryBuilder.apply(this, (query) {
      return query.addFilterCondition(FilterCondition.greaterThan(
        property: r'ownerId',
        value: '',
      ));
    });
  }

  QueryBuilder<ReviewGpsObservation, ReviewGpsObservation,
      QAfterFilterCondition> receivedAtIsNull() {
    return QueryBuilder.apply(this, (query) {
      return query.addFilterCondition(const FilterCondition.isNull(
        property: r'receivedAt',
      ));
    });
  }

  QueryBuilder<ReviewGpsObservation, ReviewGpsObservation,
      QAfterFilterCondition> receivedAtIsNotNull() {
    return QueryBuilder.apply(this, (query) {
      return query.addFilterCondition(const FilterCondition.isNotNull(
        property: r'receivedAt',
      ));
    });
  }

  QueryBuilder<ReviewGpsObservation, ReviewGpsObservation,
      QAfterFilterCondition> receivedAtEqualTo(DateTime? value) {
    return QueryBuilder.apply(this, (query) {
      return query.addFilterCondition(FilterCondition.equalTo(
        property: r'receivedAt',
        value: value,
      ));
    });
  }

  QueryBuilder<ReviewGpsObservation, ReviewGpsObservation,
      QAfterFilterCondition> receivedAtGreaterThan(
    DateTime? value, {
    bool include = false,
  }) {
    return QueryBuilder.apply(this, (query) {
      return query.addFilterCondition(FilterCondition.greaterThan(
        include: include,
        property: r'receivedAt',
        value: value,
      ));
    });
  }

  QueryBuilder<ReviewGpsObservation, ReviewGpsObservation,
      QAfterFilterCondition> receivedAtLessThan(
    DateTime? value, {
    bool include = false,
  }) {
    return QueryBuilder.apply(this, (query) {
      return query.addFilterCondition(FilterCondition.lessThan(
        include: include,
        property: r'receivedAt',
        value: value,
      ));
    });
  }

  QueryBuilder<ReviewGpsObservation, ReviewGpsObservation,
      QAfterFilterCondition> receivedAtBetween(
    DateTime? lower,
    DateTime? upper, {
    bool includeLower = true,
    bool includeUpper = true,
  }) {
    return QueryBuilder.apply(this, (query) {
      return query.addFilterCondition(FilterCondition.between(
        property: r'receivedAt',
        lower: lower,
        includeLower: includeLower,
        upper: upper,
        includeUpper: includeUpper,
      ));
    });
  }

  QueryBuilder<ReviewGpsObservation, ReviewGpsObservation,
      QAfterFilterCondition> recoveryEqualTo(bool value) {
    return QueryBuilder.apply(this, (query) {
      return query.addFilterCondition(FilterCondition.equalTo(
        property: r'recovery',
        value: value,
      ));
    });
  }

  QueryBuilder<ReviewGpsObservation, ReviewGpsObservation,
      QAfterFilterCondition> remoteRawIdIsNull() {
    return QueryBuilder.apply(this, (query) {
      return query.addFilterCondition(const FilterCondition.isNull(
        property: r'remoteRawId',
      ));
    });
  }

  QueryBuilder<ReviewGpsObservation, ReviewGpsObservation,
      QAfterFilterCondition> remoteRawIdIsNotNull() {
    return QueryBuilder.apply(this, (query) {
      return query.addFilterCondition(const FilterCondition.isNotNull(
        property: r'remoteRawId',
      ));
    });
  }

  QueryBuilder<ReviewGpsObservation, ReviewGpsObservation,
      QAfterFilterCondition> remoteRawIdEqualTo(
    String? value, {
    bool caseSensitive = true,
  }) {
    return QueryBuilder.apply(this, (query) {
      return query.addFilterCondition(FilterCondition.equalTo(
        property: r'remoteRawId',
        value: value,
        caseSensitive: caseSensitive,
      ));
    });
  }

  QueryBuilder<ReviewGpsObservation, ReviewGpsObservation,
      QAfterFilterCondition> remoteRawIdGreaterThan(
    String? value, {
    bool include = false,
    bool caseSensitive = true,
  }) {
    return QueryBuilder.apply(this, (query) {
      return query.addFilterCondition(FilterCondition.greaterThan(
        include: include,
        property: r'remoteRawId',
        value: value,
        caseSensitive: caseSensitive,
      ));
    });
  }

  QueryBuilder<ReviewGpsObservation, ReviewGpsObservation,
      QAfterFilterCondition> remoteRawIdLessThan(
    String? value, {
    bool include = false,
    bool caseSensitive = true,
  }) {
    return QueryBuilder.apply(this, (query) {
      return query.addFilterCondition(FilterCondition.lessThan(
        include: include,
        property: r'remoteRawId',
        value: value,
        caseSensitive: caseSensitive,
      ));
    });
  }

  QueryBuilder<ReviewGpsObservation, ReviewGpsObservation,
      QAfterFilterCondition> remoteRawIdBetween(
    String? lower,
    String? upper, {
    bool includeLower = true,
    bool includeUpper = true,
    bool caseSensitive = true,
  }) {
    return QueryBuilder.apply(this, (query) {
      return query.addFilterCondition(FilterCondition.between(
        property: r'remoteRawId',
        lower: lower,
        includeLower: includeLower,
        upper: upper,
        includeUpper: includeUpper,
        caseSensitive: caseSensitive,
      ));
    });
  }

  QueryBuilder<ReviewGpsObservation, ReviewGpsObservation,
      QAfterFilterCondition> remoteRawIdStartsWith(
    String value, {
    bool caseSensitive = true,
  }) {
    return QueryBuilder.apply(this, (query) {
      return query.addFilterCondition(FilterCondition.startsWith(
        property: r'remoteRawId',
        value: value,
        caseSensitive: caseSensitive,
      ));
    });
  }

  QueryBuilder<ReviewGpsObservation, ReviewGpsObservation,
      QAfterFilterCondition> remoteRawIdEndsWith(
    String value, {
    bool caseSensitive = true,
  }) {
    return QueryBuilder.apply(this, (query) {
      return query.addFilterCondition(FilterCondition.endsWith(
        property: r'remoteRawId',
        value: value,
        caseSensitive: caseSensitive,
      ));
    });
  }

  QueryBuilder<ReviewGpsObservation, ReviewGpsObservation,
          QAfterFilterCondition>
      remoteRawIdContains(String value, {bool caseSensitive = true}) {
    return QueryBuilder.apply(this, (query) {
      return query.addFilterCondition(FilterCondition.contains(
        property: r'remoteRawId',
        value: value,
        caseSensitive: caseSensitive,
      ));
    });
  }

  QueryBuilder<ReviewGpsObservation, ReviewGpsObservation,
          QAfterFilterCondition>
      remoteRawIdMatches(String pattern, {bool caseSensitive = true}) {
    return QueryBuilder.apply(this, (query) {
      return query.addFilterCondition(FilterCondition.matches(
        property: r'remoteRawId',
        wildcard: pattern,
        caseSensitive: caseSensitive,
      ));
    });
  }

  QueryBuilder<ReviewGpsObservation, ReviewGpsObservation,
      QAfterFilterCondition> remoteRawIdIsEmpty() {
    return QueryBuilder.apply(this, (query) {
      return query.addFilterCondition(FilterCondition.equalTo(
        property: r'remoteRawId',
        value: '',
      ));
    });
  }

  QueryBuilder<ReviewGpsObservation, ReviewGpsObservation,
      QAfterFilterCondition> remoteRawIdIsNotEmpty() {
    return QueryBuilder.apply(this, (query) {
      return query.addFilterCondition(FilterCondition.greaterThan(
        property: r'remoteRawId',
        value: '',
      ));
    });
  }

  QueryBuilder<ReviewGpsObservation, ReviewGpsObservation,
      QAfterFilterCondition> workoutIdEqualTo(
    String value, {
    bool caseSensitive = true,
  }) {
    return QueryBuilder.apply(this, (query) {
      return query.addFilterCondition(FilterCondition.equalTo(
        property: r'workoutId',
        value: value,
        caseSensitive: caseSensitive,
      ));
    });
  }

  QueryBuilder<ReviewGpsObservation, ReviewGpsObservation,
      QAfterFilterCondition> workoutIdGreaterThan(
    String value, {
    bool include = false,
    bool caseSensitive = true,
  }) {
    return QueryBuilder.apply(this, (query) {
      return query.addFilterCondition(FilterCondition.greaterThan(
        include: include,
        property: r'workoutId',
        value: value,
        caseSensitive: caseSensitive,
      ));
    });
  }

  QueryBuilder<ReviewGpsObservation, ReviewGpsObservation,
      QAfterFilterCondition> workoutIdLessThan(
    String value, {
    bool include = false,
    bool caseSensitive = true,
  }) {
    return QueryBuilder.apply(this, (query) {
      return query.addFilterCondition(FilterCondition.lessThan(
        include: include,
        property: r'workoutId',
        value: value,
        caseSensitive: caseSensitive,
      ));
    });
  }

  QueryBuilder<ReviewGpsObservation, ReviewGpsObservation,
      QAfterFilterCondition> workoutIdBetween(
    String lower,
    String upper, {
    bool includeLower = true,
    bool includeUpper = true,
    bool caseSensitive = true,
  }) {
    return QueryBuilder.apply(this, (query) {
      return query.addFilterCondition(FilterCondition.between(
        property: r'workoutId',
        lower: lower,
        includeLower: includeLower,
        upper: upper,
        includeUpper: includeUpper,
        caseSensitive: caseSensitive,
      ));
    });
  }

  QueryBuilder<ReviewGpsObservation, ReviewGpsObservation,
      QAfterFilterCondition> workoutIdStartsWith(
    String value, {
    bool caseSensitive = true,
  }) {
    return QueryBuilder.apply(this, (query) {
      return query.addFilterCondition(FilterCondition.startsWith(
        property: r'workoutId',
        value: value,
        caseSensitive: caseSensitive,
      ));
    });
  }

  QueryBuilder<ReviewGpsObservation, ReviewGpsObservation,
      QAfterFilterCondition> workoutIdEndsWith(
    String value, {
    bool caseSensitive = true,
  }) {
    return QueryBuilder.apply(this, (query) {
      return query.addFilterCondition(FilterCondition.endsWith(
        property: r'workoutId',
        value: value,
        caseSensitive: caseSensitive,
      ));
    });
  }

  QueryBuilder<ReviewGpsObservation, ReviewGpsObservation,
          QAfterFilterCondition>
      workoutIdContains(String value, {bool caseSensitive = true}) {
    return QueryBuilder.apply(this, (query) {
      return query.addFilterCondition(FilterCondition.contains(
        property: r'workoutId',
        value: value,
        caseSensitive: caseSensitive,
      ));
    });
  }

  QueryBuilder<ReviewGpsObservation, ReviewGpsObservation,
          QAfterFilterCondition>
      workoutIdMatches(String pattern, {bool caseSensitive = true}) {
    return QueryBuilder.apply(this, (query) {
      return query.addFilterCondition(FilterCondition.matches(
        property: r'workoutId',
        wildcard: pattern,
        caseSensitive: caseSensitive,
      ));
    });
  }

  QueryBuilder<ReviewGpsObservation, ReviewGpsObservation,
      QAfterFilterCondition> workoutIdIsEmpty() {
    return QueryBuilder.apply(this, (query) {
      return query.addFilterCondition(FilterCondition.equalTo(
        property: r'workoutId',
        value: '',
      ));
    });
  }

  QueryBuilder<ReviewGpsObservation, ReviewGpsObservation,
      QAfterFilterCondition> workoutIdIsNotEmpty() {
    return QueryBuilder.apply(this, (query) {
      return query.addFilterCondition(FilterCondition.greaterThan(
        property: r'workoutId',
        value: '',
      ));
    });
  }
}

extension ReviewGpsObservationQueryObject on QueryBuilder<ReviewGpsObservation,
    ReviewGpsObservation, QFilterCondition> {}

extension ReviewGpsObservationQueryLinks on QueryBuilder<ReviewGpsObservation,
    ReviewGpsObservation, QFilterCondition> {}

extension ReviewGpsObservationQuerySortBy
    on QueryBuilder<ReviewGpsObservation, ReviewGpsObservation, QSortBy> {
  QueryBuilder<ReviewGpsObservation, ReviewGpsObservation, QAfterSortBy>
      sortByAdmission() {
    return QueryBuilder.apply(this, (query) {
      return query.addSortBy(r'admission', Sort.asc);
    });
  }

  QueryBuilder<ReviewGpsObservation, ReviewGpsObservation, QAfterSortBy>
      sortByAdmissionDesc() {
    return QueryBuilder.apply(this, (query) {
      return query.addSortBy(r'admission', Sort.desc);
    });
  }

  QueryBuilder<ReviewGpsObservation, ReviewGpsObservation, QAfterSortBy>
      sortByClockBasis() {
    return QueryBuilder.apply(this, (query) {
      return query.addSortBy(r'clockBasis', Sort.asc);
    });
  }

  QueryBuilder<ReviewGpsObservation, ReviewGpsObservation, QAfterSortBy>
      sortByClockBasisDesc() {
    return QueryBuilder.apply(this, (query) {
      return query.addSortBy(r'clockBasis', Sort.desc);
    });
  }

  QueryBuilder<ReviewGpsObservation, ReviewGpsObservation, QAfterSortBy>
      sortByEventId() {
    return QueryBuilder.apply(this, (query) {
      return query.addSortBy(r'eventId', Sort.asc);
    });
  }

  QueryBuilder<ReviewGpsObservation, ReviewGpsObservation, QAfterSortBy>
      sortByEventIdDesc() {
    return QueryBuilder.apply(this, (query) {
      return query.addSortBy(r'eventId', Sort.desc);
    });
  }

  QueryBuilder<ReviewGpsObservation, ReviewGpsObservation, QAfterSortBy>
      sortByLocalRawId() {
    return QueryBuilder.apply(this, (query) {
      return query.addSortBy(r'localRawId', Sort.asc);
    });
  }

  QueryBuilder<ReviewGpsObservation, ReviewGpsObservation, QAfterSortBy>
      sortByLocalRawIdDesc() {
    return QueryBuilder.apply(this, (query) {
      return query.addSortBy(r'localRawId', Sort.desc);
    });
  }

  QueryBuilder<ReviewGpsObservation, ReviewGpsObservation, QAfterSortBy>
      sortByOwnerId() {
    return QueryBuilder.apply(this, (query) {
      return query.addSortBy(r'ownerId', Sort.asc);
    });
  }

  QueryBuilder<ReviewGpsObservation, ReviewGpsObservation, QAfterSortBy>
      sortByOwnerIdDesc() {
    return QueryBuilder.apply(this, (query) {
      return query.addSortBy(r'ownerId', Sort.desc);
    });
  }

  QueryBuilder<ReviewGpsObservation, ReviewGpsObservation, QAfterSortBy>
      sortByReceivedAt() {
    return QueryBuilder.apply(this, (query) {
      return query.addSortBy(r'receivedAt', Sort.asc);
    });
  }

  QueryBuilder<ReviewGpsObservation, ReviewGpsObservation, QAfterSortBy>
      sortByReceivedAtDesc() {
    return QueryBuilder.apply(this, (query) {
      return query.addSortBy(r'receivedAt', Sort.desc);
    });
  }

  QueryBuilder<ReviewGpsObservation, ReviewGpsObservation, QAfterSortBy>
      sortByRecovery() {
    return QueryBuilder.apply(this, (query) {
      return query.addSortBy(r'recovery', Sort.asc);
    });
  }

  QueryBuilder<ReviewGpsObservation, ReviewGpsObservation, QAfterSortBy>
      sortByRecoveryDesc() {
    return QueryBuilder.apply(this, (query) {
      return query.addSortBy(r'recovery', Sort.desc);
    });
  }

  QueryBuilder<ReviewGpsObservation, ReviewGpsObservation, QAfterSortBy>
      sortByRemoteRawId() {
    return QueryBuilder.apply(this, (query) {
      return query.addSortBy(r'remoteRawId', Sort.asc);
    });
  }

  QueryBuilder<ReviewGpsObservation, ReviewGpsObservation, QAfterSortBy>
      sortByRemoteRawIdDesc() {
    return QueryBuilder.apply(this, (query) {
      return query.addSortBy(r'remoteRawId', Sort.desc);
    });
  }

  QueryBuilder<ReviewGpsObservation, ReviewGpsObservation, QAfterSortBy>
      sortByWorkoutId() {
    return QueryBuilder.apply(this, (query) {
      return query.addSortBy(r'workoutId', Sort.asc);
    });
  }

  QueryBuilder<ReviewGpsObservation, ReviewGpsObservation, QAfterSortBy>
      sortByWorkoutIdDesc() {
    return QueryBuilder.apply(this, (query) {
      return query.addSortBy(r'workoutId', Sort.desc);
    });
  }
}

extension ReviewGpsObservationQuerySortThenBy
    on QueryBuilder<ReviewGpsObservation, ReviewGpsObservation, QSortThenBy> {
  QueryBuilder<ReviewGpsObservation, ReviewGpsObservation, QAfterSortBy>
      thenByAdmission() {
    return QueryBuilder.apply(this, (query) {
      return query.addSortBy(r'admission', Sort.asc);
    });
  }

  QueryBuilder<ReviewGpsObservation, ReviewGpsObservation, QAfterSortBy>
      thenByAdmissionDesc() {
    return QueryBuilder.apply(this, (query) {
      return query.addSortBy(r'admission', Sort.desc);
    });
  }

  QueryBuilder<ReviewGpsObservation, ReviewGpsObservation, QAfterSortBy>
      thenByClockBasis() {
    return QueryBuilder.apply(this, (query) {
      return query.addSortBy(r'clockBasis', Sort.asc);
    });
  }

  QueryBuilder<ReviewGpsObservation, ReviewGpsObservation, QAfterSortBy>
      thenByClockBasisDesc() {
    return QueryBuilder.apply(this, (query) {
      return query.addSortBy(r'clockBasis', Sort.desc);
    });
  }

  QueryBuilder<ReviewGpsObservation, ReviewGpsObservation, QAfterSortBy>
      thenByEventId() {
    return QueryBuilder.apply(this, (query) {
      return query.addSortBy(r'eventId', Sort.asc);
    });
  }

  QueryBuilder<ReviewGpsObservation, ReviewGpsObservation, QAfterSortBy>
      thenByEventIdDesc() {
    return QueryBuilder.apply(this, (query) {
      return query.addSortBy(r'eventId', Sort.desc);
    });
  }

  QueryBuilder<ReviewGpsObservation, ReviewGpsObservation, QAfterSortBy>
      thenById() {
    return QueryBuilder.apply(this, (query) {
      return query.addSortBy(r'id', Sort.asc);
    });
  }

  QueryBuilder<ReviewGpsObservation, ReviewGpsObservation, QAfterSortBy>
      thenByIdDesc() {
    return QueryBuilder.apply(this, (query) {
      return query.addSortBy(r'id', Sort.desc);
    });
  }

  QueryBuilder<ReviewGpsObservation, ReviewGpsObservation, QAfterSortBy>
      thenByLocalRawId() {
    return QueryBuilder.apply(this, (query) {
      return query.addSortBy(r'localRawId', Sort.asc);
    });
  }

  QueryBuilder<ReviewGpsObservation, ReviewGpsObservation, QAfterSortBy>
      thenByLocalRawIdDesc() {
    return QueryBuilder.apply(this, (query) {
      return query.addSortBy(r'localRawId', Sort.desc);
    });
  }

  QueryBuilder<ReviewGpsObservation, ReviewGpsObservation, QAfterSortBy>
      thenByOwnerId() {
    return QueryBuilder.apply(this, (query) {
      return query.addSortBy(r'ownerId', Sort.asc);
    });
  }

  QueryBuilder<ReviewGpsObservation, ReviewGpsObservation, QAfterSortBy>
      thenByOwnerIdDesc() {
    return QueryBuilder.apply(this, (query) {
      return query.addSortBy(r'ownerId', Sort.desc);
    });
  }

  QueryBuilder<ReviewGpsObservation, ReviewGpsObservation, QAfterSortBy>
      thenByReceivedAt() {
    return QueryBuilder.apply(this, (query) {
      return query.addSortBy(r'receivedAt', Sort.asc);
    });
  }

  QueryBuilder<ReviewGpsObservation, ReviewGpsObservation, QAfterSortBy>
      thenByReceivedAtDesc() {
    return QueryBuilder.apply(this, (query) {
      return query.addSortBy(r'receivedAt', Sort.desc);
    });
  }

  QueryBuilder<ReviewGpsObservation, ReviewGpsObservation, QAfterSortBy>
      thenByRecovery() {
    return QueryBuilder.apply(this, (query) {
      return query.addSortBy(r'recovery', Sort.asc);
    });
  }

  QueryBuilder<ReviewGpsObservation, ReviewGpsObservation, QAfterSortBy>
      thenByRecoveryDesc() {
    return QueryBuilder.apply(this, (query) {
      return query.addSortBy(r'recovery', Sort.desc);
    });
  }

  QueryBuilder<ReviewGpsObservation, ReviewGpsObservation, QAfterSortBy>
      thenByRemoteRawId() {
    return QueryBuilder.apply(this, (query) {
      return query.addSortBy(r'remoteRawId', Sort.asc);
    });
  }

  QueryBuilder<ReviewGpsObservation, ReviewGpsObservation, QAfterSortBy>
      thenByRemoteRawIdDesc() {
    return QueryBuilder.apply(this, (query) {
      return query.addSortBy(r'remoteRawId', Sort.desc);
    });
  }

  QueryBuilder<ReviewGpsObservation, ReviewGpsObservation, QAfterSortBy>
      thenByWorkoutId() {
    return QueryBuilder.apply(this, (query) {
      return query.addSortBy(r'workoutId', Sort.asc);
    });
  }

  QueryBuilder<ReviewGpsObservation, ReviewGpsObservation, QAfterSortBy>
      thenByWorkoutIdDesc() {
    return QueryBuilder.apply(this, (query) {
      return query.addSortBy(r'workoutId', Sort.desc);
    });
  }
}

extension ReviewGpsObservationQueryWhereDistinct
    on QueryBuilder<ReviewGpsObservation, ReviewGpsObservation, QDistinct> {
  QueryBuilder<ReviewGpsObservation, ReviewGpsObservation, QDistinct>
      distinctByAdmission({bool caseSensitive = true}) {
    return QueryBuilder.apply(this, (query) {
      return query.addDistinctBy(r'admission', caseSensitive: caseSensitive);
    });
  }

  QueryBuilder<ReviewGpsObservation, ReviewGpsObservation, QDistinct>
      distinctByClockBasis({bool caseSensitive = true}) {
    return QueryBuilder.apply(this, (query) {
      return query.addDistinctBy(r'clockBasis', caseSensitive: caseSensitive);
    });
  }

  QueryBuilder<ReviewGpsObservation, ReviewGpsObservation, QDistinct>
      distinctByEventId({bool caseSensitive = true}) {
    return QueryBuilder.apply(this, (query) {
      return query.addDistinctBy(r'eventId', caseSensitive: caseSensitive);
    });
  }

  QueryBuilder<ReviewGpsObservation, ReviewGpsObservation, QDistinct>
      distinctByLocalRawId() {
    return QueryBuilder.apply(this, (query) {
      return query.addDistinctBy(r'localRawId');
    });
  }

  QueryBuilder<ReviewGpsObservation, ReviewGpsObservation, QDistinct>
      distinctByOwnerId({bool caseSensitive = true}) {
    return QueryBuilder.apply(this, (query) {
      return query.addDistinctBy(r'ownerId', caseSensitive: caseSensitive);
    });
  }

  QueryBuilder<ReviewGpsObservation, ReviewGpsObservation, QDistinct>
      distinctByReceivedAt() {
    return QueryBuilder.apply(this, (query) {
      return query.addDistinctBy(r'receivedAt');
    });
  }

  QueryBuilder<ReviewGpsObservation, ReviewGpsObservation, QDistinct>
      distinctByRecovery() {
    return QueryBuilder.apply(this, (query) {
      return query.addDistinctBy(r'recovery');
    });
  }

  QueryBuilder<ReviewGpsObservation, ReviewGpsObservation, QDistinct>
      distinctByRemoteRawId({bool caseSensitive = true}) {
    return QueryBuilder.apply(this, (query) {
      return query.addDistinctBy(r'remoteRawId', caseSensitive: caseSensitive);
    });
  }

  QueryBuilder<ReviewGpsObservation, ReviewGpsObservation, QDistinct>
      distinctByWorkoutId({bool caseSensitive = true}) {
    return QueryBuilder.apply(this, (query) {
      return query.addDistinctBy(r'workoutId', caseSensitive: caseSensitive);
    });
  }
}

extension ReviewGpsObservationQueryProperty on QueryBuilder<
    ReviewGpsObservation, ReviewGpsObservation, QQueryProperty> {
  QueryBuilder<ReviewGpsObservation, int, QQueryOperations> idProperty() {
    return QueryBuilder.apply(this, (query) {
      return query.addPropertyName(r'id');
    });
  }

  QueryBuilder<ReviewGpsObservation, String, QQueryOperations>
      admissionProperty() {
    return QueryBuilder.apply(this, (query) {
      return query.addPropertyName(r'admission');
    });
  }

  QueryBuilder<ReviewGpsObservation, String, QQueryOperations>
      clockBasisProperty() {
    return QueryBuilder.apply(this, (query) {
      return query.addPropertyName(r'clockBasis');
    });
  }

  QueryBuilder<ReviewGpsObservation, String, QQueryOperations>
      eventIdProperty() {
    return QueryBuilder.apply(this, (query) {
      return query.addPropertyName(r'eventId');
    });
  }

  QueryBuilder<ReviewGpsObservation, int, QQueryOperations>
      localRawIdProperty() {
    return QueryBuilder.apply(this, (query) {
      return query.addPropertyName(r'localRawId');
    });
  }

  QueryBuilder<ReviewGpsObservation, String, QQueryOperations>
      ownerIdProperty() {
    return QueryBuilder.apply(this, (query) {
      return query.addPropertyName(r'ownerId');
    });
  }

  QueryBuilder<ReviewGpsObservation, DateTime?, QQueryOperations>
      receivedAtProperty() {
    return QueryBuilder.apply(this, (query) {
      return query.addPropertyName(r'receivedAt');
    });
  }

  QueryBuilder<ReviewGpsObservation, bool, QQueryOperations>
      recoveryProperty() {
    return QueryBuilder.apply(this, (query) {
      return query.addPropertyName(r'recovery');
    });
  }

  QueryBuilder<ReviewGpsObservation, String?, QQueryOperations>
      remoteRawIdProperty() {
    return QueryBuilder.apply(this, (query) {
      return query.addPropertyName(r'remoteRawId');
    });
  }

  QueryBuilder<ReviewGpsObservation, String, QQueryOperations>
      workoutIdProperty() {
    return QueryBuilder.apply(this, (query) {
      return query.addPropertyName(r'workoutId');
    });
  }
}

// coverage:ignore-file
// ignore_for_file: duplicate_ignore, non_constant_identifier_names, constant_identifier_names, invalid_use_of_protected_member, unnecessary_cast, prefer_const_constructors, lines_longer_than_80_chars, require_trailing_commas, inference_failure_on_function_invocation, unnecessary_parenthesis, unnecessary_raw_strings, unnecessary_null_checks, join_return_with_assignment, prefer_final_locals, avoid_js_rounded_ints, avoid_positional_boolean_parameters, always_specify_types

extension GetReviewGpsClosureCollection on Isar {
  IsarCollection<ReviewGpsClosure> get reviewGpsClosures => this.collection();
}

const ReviewGpsClosureSchema = CollectionSchema(
  name: r'ReviewGpsClosure',
  id: 1949042961862051102,
  properties: {
    r'ownerWorkoutKey': PropertySchema(
      id: 0,
      name: r'ownerWorkoutKey',
      type: IsarType.string,
    )
  },
  estimateSize: _reviewGpsClosureEstimateSize,
  serialize: _reviewGpsClosureSerialize,
  deserialize: _reviewGpsClosureDeserialize,
  deserializeProp: _reviewGpsClosureDeserializeProp,
  idName: r'id',
  indexes: {
    r'ownerWorkoutKey': IndexSchema(
      id: 7389706323851030719,
      name: r'ownerWorkoutKey',
      unique: true,
      replace: false,
      properties: [
        IndexPropertySchema(
          name: r'ownerWorkoutKey',
          type: IndexType.hash,
          caseSensitive: true,
        )
      ],
    )
  },
  links: {},
  embeddedSchemas: {},
  getId: _reviewGpsClosureGetId,
  getLinks: _reviewGpsClosureGetLinks,
  attach: _reviewGpsClosureAttach,
  version: '3.1.0+1',
);

int _reviewGpsClosureEstimateSize(
  ReviewGpsClosure object,
  List<int> offsets,
  Map<Type, List<int>> allOffsets,
) {
  var bytesCount = offsets.last;
  bytesCount += 3 + object.ownerWorkoutKey.length * 3;
  return bytesCount;
}

void _reviewGpsClosureSerialize(
  ReviewGpsClosure object,
  IsarWriter writer,
  List<int> offsets,
  Map<Type, List<int>> allOffsets,
) {
  writer.writeString(offsets[0], object.ownerWorkoutKey);
}

ReviewGpsClosure _reviewGpsClosureDeserialize(
  Id id,
  IsarReader reader,
  List<int> offsets,
  Map<Type, List<int>> allOffsets,
) {
  final object = ReviewGpsClosure();
  object.id = id;
  object.ownerWorkoutKey = reader.readString(offsets[0]);
  return object;
}

P _reviewGpsClosureDeserializeProp<P>(
  IsarReader reader,
  int propertyId,
  int offset,
  Map<Type, List<int>> allOffsets,
) {
  switch (propertyId) {
    case 0:
      return (reader.readString(offset)) as P;
    default:
      throw IsarError('Unknown property with id $propertyId');
  }
}

Id _reviewGpsClosureGetId(ReviewGpsClosure object) {
  return object.id;
}

List<IsarLinkBase<dynamic>> _reviewGpsClosureGetLinks(ReviewGpsClosure object) {
  return [];
}

void _reviewGpsClosureAttach(
    IsarCollection<dynamic> col, Id id, ReviewGpsClosure object) {
  object.id = id;
}

extension ReviewGpsClosureByIndex on IsarCollection<ReviewGpsClosure> {
  Future<ReviewGpsClosure?> getByOwnerWorkoutKey(String ownerWorkoutKey) {
    return getByIndex(r'ownerWorkoutKey', [ownerWorkoutKey]);
  }

  ReviewGpsClosure? getByOwnerWorkoutKeySync(String ownerWorkoutKey) {
    return getByIndexSync(r'ownerWorkoutKey', [ownerWorkoutKey]);
  }

  Future<bool> deleteByOwnerWorkoutKey(String ownerWorkoutKey) {
    return deleteByIndex(r'ownerWorkoutKey', [ownerWorkoutKey]);
  }

  bool deleteByOwnerWorkoutKeySync(String ownerWorkoutKey) {
    return deleteByIndexSync(r'ownerWorkoutKey', [ownerWorkoutKey]);
  }

  Future<List<ReviewGpsClosure?>> getAllByOwnerWorkoutKey(
      List<String> ownerWorkoutKeyValues) {
    final values = ownerWorkoutKeyValues.map((e) => [e]).toList();
    return getAllByIndex(r'ownerWorkoutKey', values);
  }

  List<ReviewGpsClosure?> getAllByOwnerWorkoutKeySync(
      List<String> ownerWorkoutKeyValues) {
    final values = ownerWorkoutKeyValues.map((e) => [e]).toList();
    return getAllByIndexSync(r'ownerWorkoutKey', values);
  }

  Future<int> deleteAllByOwnerWorkoutKey(List<String> ownerWorkoutKeyValues) {
    final values = ownerWorkoutKeyValues.map((e) => [e]).toList();
    return deleteAllByIndex(r'ownerWorkoutKey', values);
  }

  int deleteAllByOwnerWorkoutKeySync(List<String> ownerWorkoutKeyValues) {
    final values = ownerWorkoutKeyValues.map((e) => [e]).toList();
    return deleteAllByIndexSync(r'ownerWorkoutKey', values);
  }

  Future<Id> putByOwnerWorkoutKey(ReviewGpsClosure object) {
    return putByIndex(r'ownerWorkoutKey', object);
  }

  Id putByOwnerWorkoutKeySync(ReviewGpsClosure object,
      {bool saveLinks = true}) {
    return putByIndexSync(r'ownerWorkoutKey', object, saveLinks: saveLinks);
  }

  Future<List<Id>> putAllByOwnerWorkoutKey(List<ReviewGpsClosure> objects) {
    return putAllByIndex(r'ownerWorkoutKey', objects);
  }

  List<Id> putAllByOwnerWorkoutKeySync(List<ReviewGpsClosure> objects,
      {bool saveLinks = true}) {
    return putAllByIndexSync(r'ownerWorkoutKey', objects, saveLinks: saveLinks);
  }
}

extension ReviewGpsClosureQueryWhereSort
    on QueryBuilder<ReviewGpsClosure, ReviewGpsClosure, QWhere> {
  QueryBuilder<ReviewGpsClosure, ReviewGpsClosure, QAfterWhere> anyId() {
    return QueryBuilder.apply(this, (query) {
      return query.addWhereClause(const IdWhereClause.any());
    });
  }
}

extension ReviewGpsClosureQueryWhere
    on QueryBuilder<ReviewGpsClosure, ReviewGpsClosure, QWhereClause> {
  QueryBuilder<ReviewGpsClosure, ReviewGpsClosure, QAfterWhereClause> idEqualTo(
      Id id) {
    return QueryBuilder.apply(this, (query) {
      return query.addWhereClause(IdWhereClause.between(
        lower: id,
        upper: id,
      ));
    });
  }

  QueryBuilder<ReviewGpsClosure, ReviewGpsClosure, QAfterWhereClause>
      idNotEqualTo(Id id) {
    return QueryBuilder.apply(this, (query) {
      if (query.whereSort == Sort.asc) {
        return query
            .addWhereClause(
              IdWhereClause.lessThan(upper: id, includeUpper: false),
            )
            .addWhereClause(
              IdWhereClause.greaterThan(lower: id, includeLower: false),
            );
      } else {
        return query
            .addWhereClause(
              IdWhereClause.greaterThan(lower: id, includeLower: false),
            )
            .addWhereClause(
              IdWhereClause.lessThan(upper: id, includeUpper: false),
            );
      }
    });
  }

  QueryBuilder<ReviewGpsClosure, ReviewGpsClosure, QAfterWhereClause>
      idGreaterThan(Id id, {bool include = false}) {
    return QueryBuilder.apply(this, (query) {
      return query.addWhereClause(
        IdWhereClause.greaterThan(lower: id, includeLower: include),
      );
    });
  }

  QueryBuilder<ReviewGpsClosure, ReviewGpsClosure, QAfterWhereClause>
      idLessThan(Id id, {bool include = false}) {
    return QueryBuilder.apply(this, (query) {
      return query.addWhereClause(
        IdWhereClause.lessThan(upper: id, includeUpper: include),
      );
    });
  }

  QueryBuilder<ReviewGpsClosure, ReviewGpsClosure, QAfterWhereClause> idBetween(
    Id lowerId,
    Id upperId, {
    bool includeLower = true,
    bool includeUpper = true,
  }) {
    return QueryBuilder.apply(this, (query) {
      return query.addWhereClause(IdWhereClause.between(
        lower: lowerId,
        includeLower: includeLower,
        upper: upperId,
        includeUpper: includeUpper,
      ));
    });
  }

  QueryBuilder<ReviewGpsClosure, ReviewGpsClosure, QAfterWhereClause>
      ownerWorkoutKeyEqualTo(String ownerWorkoutKey) {
    return QueryBuilder.apply(this, (query) {
      return query.addWhereClause(IndexWhereClause.equalTo(
        indexName: r'ownerWorkoutKey',
        value: [ownerWorkoutKey],
      ));
    });
  }

  QueryBuilder<ReviewGpsClosure, ReviewGpsClosure, QAfterWhereClause>
      ownerWorkoutKeyNotEqualTo(String ownerWorkoutKey) {
    return QueryBuilder.apply(this, (query) {
      if (query.whereSort == Sort.asc) {
        return query
            .addWhereClause(IndexWhereClause.between(
              indexName: r'ownerWorkoutKey',
              lower: [],
              upper: [ownerWorkoutKey],
              includeUpper: false,
            ))
            .addWhereClause(IndexWhereClause.between(
              indexName: r'ownerWorkoutKey',
              lower: [ownerWorkoutKey],
              includeLower: false,
              upper: [],
            ));
      } else {
        return query
            .addWhereClause(IndexWhereClause.between(
              indexName: r'ownerWorkoutKey',
              lower: [ownerWorkoutKey],
              includeLower: false,
              upper: [],
            ))
            .addWhereClause(IndexWhereClause.between(
              indexName: r'ownerWorkoutKey',
              lower: [],
              upper: [ownerWorkoutKey],
              includeUpper: false,
            ));
      }
    });
  }
}

extension ReviewGpsClosureQueryFilter
    on QueryBuilder<ReviewGpsClosure, ReviewGpsClosure, QFilterCondition> {
  QueryBuilder<ReviewGpsClosure, ReviewGpsClosure, QAfterFilterCondition>
      idEqualTo(Id value) {
    return QueryBuilder.apply(this, (query) {
      return query.addFilterCondition(FilterCondition.equalTo(
        property: r'id',
        value: value,
      ));
    });
  }

  QueryBuilder<ReviewGpsClosure, ReviewGpsClosure, QAfterFilterCondition>
      idGreaterThan(
    Id value, {
    bool include = false,
  }) {
    return QueryBuilder.apply(this, (query) {
      return query.addFilterCondition(FilterCondition.greaterThan(
        include: include,
        property: r'id',
        value: value,
      ));
    });
  }

  QueryBuilder<ReviewGpsClosure, ReviewGpsClosure, QAfterFilterCondition>
      idLessThan(
    Id value, {
    bool include = false,
  }) {
    return QueryBuilder.apply(this, (query) {
      return query.addFilterCondition(FilterCondition.lessThan(
        include: include,
        property: r'id',
        value: value,
      ));
    });
  }

  QueryBuilder<ReviewGpsClosure, ReviewGpsClosure, QAfterFilterCondition>
      idBetween(
    Id lower,
    Id upper, {
    bool includeLower = true,
    bool includeUpper = true,
  }) {
    return QueryBuilder.apply(this, (query) {
      return query.addFilterCondition(FilterCondition.between(
        property: r'id',
        lower: lower,
        includeLower: includeLower,
        upper: upper,
        includeUpper: includeUpper,
      ));
    });
  }

  QueryBuilder<ReviewGpsClosure, ReviewGpsClosure, QAfterFilterCondition>
      ownerWorkoutKeyEqualTo(
    String value, {
    bool caseSensitive = true,
  }) {
    return QueryBuilder.apply(this, (query) {
      return query.addFilterCondition(FilterCondition.equalTo(
        property: r'ownerWorkoutKey',
        value: value,
        caseSensitive: caseSensitive,
      ));
    });
  }

  QueryBuilder<ReviewGpsClosure, ReviewGpsClosure, QAfterFilterCondition>
      ownerWorkoutKeyGreaterThan(
    String value, {
    bool include = false,
    bool caseSensitive = true,
  }) {
    return QueryBuilder.apply(this, (query) {
      return query.addFilterCondition(FilterCondition.greaterThan(
        include: include,
        property: r'ownerWorkoutKey',
        value: value,
        caseSensitive: caseSensitive,
      ));
    });
  }

  QueryBuilder<ReviewGpsClosure, ReviewGpsClosure, QAfterFilterCondition>
      ownerWorkoutKeyLessThan(
    String value, {
    bool include = false,
    bool caseSensitive = true,
  }) {
    return QueryBuilder.apply(this, (query) {
      return query.addFilterCondition(FilterCondition.lessThan(
        include: include,
        property: r'ownerWorkoutKey',
        value: value,
        caseSensitive: caseSensitive,
      ));
    });
  }

  QueryBuilder<ReviewGpsClosure, ReviewGpsClosure, QAfterFilterCondition>
      ownerWorkoutKeyBetween(
    String lower,
    String upper, {
    bool includeLower = true,
    bool includeUpper = true,
    bool caseSensitive = true,
  }) {
    return QueryBuilder.apply(this, (query) {
      return query.addFilterCondition(FilterCondition.between(
        property: r'ownerWorkoutKey',
        lower: lower,
        includeLower: includeLower,
        upper: upper,
        includeUpper: includeUpper,
        caseSensitive: caseSensitive,
      ));
    });
  }

  QueryBuilder<ReviewGpsClosure, ReviewGpsClosure, QAfterFilterCondition>
      ownerWorkoutKeyStartsWith(
    String value, {
    bool caseSensitive = true,
  }) {
    return QueryBuilder.apply(this, (query) {
      return query.addFilterCondition(FilterCondition.startsWith(
        property: r'ownerWorkoutKey',
        value: value,
        caseSensitive: caseSensitive,
      ));
    });
  }

  QueryBuilder<ReviewGpsClosure, ReviewGpsClosure, QAfterFilterCondition>
      ownerWorkoutKeyEndsWith(
    String value, {
    bool caseSensitive = true,
  }) {
    return QueryBuilder.apply(this, (query) {
      return query.addFilterCondition(FilterCondition.endsWith(
        property: r'ownerWorkoutKey',
        value: value,
        caseSensitive: caseSensitive,
      ));
    });
  }

  QueryBuilder<ReviewGpsClosure, ReviewGpsClosure, QAfterFilterCondition>
      ownerWorkoutKeyContains(String value, {bool caseSensitive = true}) {
    return QueryBuilder.apply(this, (query) {
      return query.addFilterCondition(FilterCondition.contains(
        property: r'ownerWorkoutKey',
        value: value,
        caseSensitive: caseSensitive,
      ));
    });
  }

  QueryBuilder<ReviewGpsClosure, ReviewGpsClosure, QAfterFilterCondition>
      ownerWorkoutKeyMatches(String pattern, {bool caseSensitive = true}) {
    return QueryBuilder.apply(this, (query) {
      return query.addFilterCondition(FilterCondition.matches(
        property: r'ownerWorkoutKey',
        wildcard: pattern,
        caseSensitive: caseSensitive,
      ));
    });
  }

  QueryBuilder<ReviewGpsClosure, ReviewGpsClosure, QAfterFilterCondition>
      ownerWorkoutKeyIsEmpty() {
    return QueryBuilder.apply(this, (query) {
      return query.addFilterCondition(FilterCondition.equalTo(
        property: r'ownerWorkoutKey',
        value: '',
      ));
    });
  }

  QueryBuilder<ReviewGpsClosure, ReviewGpsClosure, QAfterFilterCondition>
      ownerWorkoutKeyIsNotEmpty() {
    return QueryBuilder.apply(this, (query) {
      return query.addFilterCondition(FilterCondition.greaterThan(
        property: r'ownerWorkoutKey',
        value: '',
      ));
    });
  }
}

extension ReviewGpsClosureQueryObject
    on QueryBuilder<ReviewGpsClosure, ReviewGpsClosure, QFilterCondition> {}

extension ReviewGpsClosureQueryLinks
    on QueryBuilder<ReviewGpsClosure, ReviewGpsClosure, QFilterCondition> {}

extension ReviewGpsClosureQuerySortBy
    on QueryBuilder<ReviewGpsClosure, ReviewGpsClosure, QSortBy> {
  QueryBuilder<ReviewGpsClosure, ReviewGpsClosure, QAfterSortBy>
      sortByOwnerWorkoutKey() {
    return QueryBuilder.apply(this, (query) {
      return query.addSortBy(r'ownerWorkoutKey', Sort.asc);
    });
  }

  QueryBuilder<ReviewGpsClosure, ReviewGpsClosure, QAfterSortBy>
      sortByOwnerWorkoutKeyDesc() {
    return QueryBuilder.apply(this, (query) {
      return query.addSortBy(r'ownerWorkoutKey', Sort.desc);
    });
  }
}

extension ReviewGpsClosureQuerySortThenBy
    on QueryBuilder<ReviewGpsClosure, ReviewGpsClosure, QSortThenBy> {
  QueryBuilder<ReviewGpsClosure, ReviewGpsClosure, QAfterSortBy> thenById() {
    return QueryBuilder.apply(this, (query) {
      return query.addSortBy(r'id', Sort.asc);
    });
  }

  QueryBuilder<ReviewGpsClosure, ReviewGpsClosure, QAfterSortBy>
      thenByIdDesc() {
    return QueryBuilder.apply(this, (query) {
      return query.addSortBy(r'id', Sort.desc);
    });
  }

  QueryBuilder<ReviewGpsClosure, ReviewGpsClosure, QAfterSortBy>
      thenByOwnerWorkoutKey() {
    return QueryBuilder.apply(this, (query) {
      return query.addSortBy(r'ownerWorkoutKey', Sort.asc);
    });
  }

  QueryBuilder<ReviewGpsClosure, ReviewGpsClosure, QAfterSortBy>
      thenByOwnerWorkoutKeyDesc() {
    return QueryBuilder.apply(this, (query) {
      return query.addSortBy(r'ownerWorkoutKey', Sort.desc);
    });
  }
}

extension ReviewGpsClosureQueryWhereDistinct
    on QueryBuilder<ReviewGpsClosure, ReviewGpsClosure, QDistinct> {
  QueryBuilder<ReviewGpsClosure, ReviewGpsClosure, QDistinct>
      distinctByOwnerWorkoutKey({bool caseSensitive = true}) {
    return QueryBuilder.apply(this, (query) {
      return query.addDistinctBy(r'ownerWorkoutKey',
          caseSensitive: caseSensitive);
    });
  }
}

extension ReviewGpsClosureQueryProperty
    on QueryBuilder<ReviewGpsClosure, ReviewGpsClosure, QQueryProperty> {
  QueryBuilder<ReviewGpsClosure, int, QQueryOperations> idProperty() {
    return QueryBuilder.apply(this, (query) {
      return query.addPropertyName(r'id');
    });
  }

  QueryBuilder<ReviewGpsClosure, String, QQueryOperations>
      ownerWorkoutKeyProperty() {
    return QueryBuilder.apply(this, (query) {
      return query.addPropertyName(r'ownerWorkoutKey');
    });
  }
}
