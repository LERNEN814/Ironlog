// GENERATED CODE - DO NOT MODIFY BY HAND
// coverage:ignore-file
// ignore_for_file: type=lint, type=warning, deprecated_member_use, deprecated_member_use_from_same_package
// ignore_for_file: unused_element, deprecated_member_use, deprecated_member_use_from_same_package, use_function_type_syntax_for_parameters, unnecessary_const, avoid_init_to_null, invalid_override_different_default_values_named, prefer_expression_function_bodies, annotate_overrides, invalid_annotation_target, unnecessary_question_mark

part of 'workout_routine_template.dart';

// **************************************************************************
// FreezedGenerator
// **************************************************************************

// GENERATED CODE - DO NOT MODIFY BY HAND
// dart format off
T _$identity<T>(T value) => value;

/// @nodoc
mixin _$WorkoutRoutineExercise {

 ExerciseTemplate get exerciseSnapshot; int get defaultSets; int get defaultReps; double get defaultWeight;
/// Create a copy of WorkoutRoutineExercise
/// with the given fields replaced by the non-null parameter values.
@JsonKey(includeFromJson: false, includeToJson: false)
@pragma('vm:prefer-inline')
$WorkoutRoutineExerciseCopyWith<WorkoutRoutineExercise> get copyWith => _$WorkoutRoutineExerciseCopyWithImpl<WorkoutRoutineExercise>(this as WorkoutRoutineExercise, _$identity);

  /// Serializes this WorkoutRoutineExercise to a JSON map.
  Map<String, dynamic> toJson();


@override
bool operator ==(Object other) {
  final _this = this as WorkoutRoutineExercise;
  return identical(this, other) || (other.runtimeType == runtimeType&&other is WorkoutRoutineExercise&&(identical(other.exerciseSnapshot, _this.exerciseSnapshot) || other.exerciseSnapshot == _this.exerciseSnapshot)&&(identical(other.defaultSets, _this.defaultSets) || other.defaultSets == _this.defaultSets)&&(identical(other.defaultReps, _this.defaultReps) || other.defaultReps == _this.defaultReps)&&(identical(other.defaultWeight, _this.defaultWeight) || other.defaultWeight == _this.defaultWeight));
}

@JsonKey(includeFromJson: false, includeToJson: false)
@override
int get hashCode {
  final _this = this as WorkoutRoutineExercise;
  return Object.hash(runtimeType,_this.exerciseSnapshot,_this.defaultSets,_this.defaultReps,_this.defaultWeight);
}

@override
String toString() {
  final _this = this as WorkoutRoutineExercise;
  return 'WorkoutRoutineExercise(exerciseSnapshot: ${_this.exerciseSnapshot}, defaultSets: ${_this.defaultSets}, defaultReps: ${_this.defaultReps}, defaultWeight: ${_this.defaultWeight})';
}


}

/// @nodoc
abstract mixin class $WorkoutRoutineExerciseCopyWith<$Res>  {
  factory $WorkoutRoutineExerciseCopyWith(WorkoutRoutineExercise value, $Res Function(WorkoutRoutineExercise) _then) = _$WorkoutRoutineExerciseCopyWithImpl;
@useResult
$Res call({
 ExerciseTemplate exerciseSnapshot, int defaultSets, int defaultReps, double defaultWeight
});


$ExerciseTemplateCopyWith<$Res> get exerciseSnapshot;

}
/// @nodoc
class _$WorkoutRoutineExerciseCopyWithImpl<$Res>
    implements $WorkoutRoutineExerciseCopyWith<$Res> {
  _$WorkoutRoutineExerciseCopyWithImpl(this._self, this._then);

  final WorkoutRoutineExercise _self;
  final $Res Function(WorkoutRoutineExercise) _then;

/// Create a copy of WorkoutRoutineExercise
/// with the given fields replaced by the non-null parameter values.
@pragma('vm:prefer-inline') @override $Res call({Object? exerciseSnapshot = null,Object? defaultSets = null,Object? defaultReps = null,Object? defaultWeight = null,}) {
  return _then(WorkoutRoutineExercise(
exerciseSnapshot: null == exerciseSnapshot ? _self.exerciseSnapshot : exerciseSnapshot // ignore: cast_nullable_to_non_nullable
as ExerciseTemplate,defaultSets: null == defaultSets ? _self.defaultSets : defaultSets // ignore: cast_nullable_to_non_nullable
as int,defaultReps: null == defaultReps ? _self.defaultReps : defaultReps // ignore: cast_nullable_to_non_nullable
as int,defaultWeight: null == defaultWeight ? _self.defaultWeight : defaultWeight // ignore: cast_nullable_to_non_nullable
as double,
  ));
}
/// Create a copy of WorkoutRoutineExercise
/// with the given fields replaced by the non-null parameter values.
@override
@pragma('vm:prefer-inline')
$ExerciseTemplateCopyWith<$Res> get exerciseSnapshot {
  
  return $ExerciseTemplateCopyWith<$Res>(_self.exerciseSnapshot, (value) {
    return _then(_self.copyWith(exerciseSnapshot: value));
  });
}
}


/// Adds pattern-matching-related methods to [WorkoutRoutineExercise].
extension WorkoutRoutineExercisePatterns on WorkoutRoutineExercise {
/// A variant of `map` that fallback to returning `orElse`.
///
/// It is equivalent to doing:
/// ```dart
/// switch (sealedClass) {
///   case final Subclass value:
///     return ...;
///   case _:
///     return orElse();
/// }
/// ```

@optionalTypeArgs TResult maybeMap<TResult extends Object?>(TResult Function( _WorkoutRoutineExercise value)?  $default,{required TResult orElse(),}){
final _that = this;
switch (_that) {
case _WorkoutRoutineExercise() when $default != null:
return $default(_that);case _:
  return orElse();

}
}
/// A `switch`-like method, using callbacks.
///
/// Callbacks receives the raw object, upcasted.
/// It is equivalent to doing:
/// ```dart
/// switch (sealedClass) {
///   case final Subclass value:
///     return ...;
///   case final Subclass2 value:
///     return ...;
/// }
/// ```

@optionalTypeArgs TResult map<TResult extends Object?>(TResult Function( _WorkoutRoutineExercise value)  $default,){
final _that = this;
switch (_that) {
case _WorkoutRoutineExercise():
return $default(_that);case _:
  throw StateError('Unexpected subclass');

}
}
/// A variant of `map` that fallback to returning `null`.
///
/// It is equivalent to doing:
/// ```dart
/// switch (sealedClass) {
///   case final Subclass value:
///     return ...;
///   case _:
///     return null;
/// }
/// ```

@optionalTypeArgs TResult? mapOrNull<TResult extends Object?>(TResult? Function( _WorkoutRoutineExercise value)?  $default,){
final _that = this;
switch (_that) {
case _WorkoutRoutineExercise() when $default != null:
return $default(_that);case _:
  return null;

}
}
/// A variant of `when` that fallback to an `orElse` callback.
///
/// It is equivalent to doing:
/// ```dart
/// switch (sealedClass) {
///   case Subclass(:final field):
///     return ...;
///   case _:
///     return orElse();
/// }
/// ```

@optionalTypeArgs TResult maybeWhen<TResult extends Object?>(TResult Function( ExerciseTemplate exerciseSnapshot,  int defaultSets,  int defaultReps,  double defaultWeight)?  $default,{required TResult orElse(),}) {final _that = this;
switch (_that) {
case _WorkoutRoutineExercise() when $default != null:
return $default(_that.exerciseSnapshot,_that.defaultSets,_that.defaultReps,_that.defaultWeight);case _:
  return orElse();

}
}
/// A `switch`-like method, using callbacks.
///
/// As opposed to `map`, this offers destructuring.
/// It is equivalent to doing:
/// ```dart
/// switch (sealedClass) {
///   case Subclass(:final field):
///     return ...;
///   case Subclass2(:final field2):
///     return ...;
/// }
/// ```

@optionalTypeArgs TResult when<TResult extends Object?>(TResult Function( ExerciseTemplate exerciseSnapshot,  int defaultSets,  int defaultReps,  double defaultWeight)  $default,) {final _that = this;
switch (_that) {
case _WorkoutRoutineExercise():
return $default(_that.exerciseSnapshot,_that.defaultSets,_that.defaultReps,_that.defaultWeight);case _:
  throw StateError('Unexpected subclass');

}
}
/// A variant of `when` that fallback to returning `null`
///
/// It is equivalent to doing:
/// ```dart
/// switch (sealedClass) {
///   case Subclass(:final field):
///     return ...;
///   case _:
///     return null;
/// }
/// ```

@optionalTypeArgs TResult? whenOrNull<TResult extends Object?>(TResult? Function( ExerciseTemplate exerciseSnapshot,  int defaultSets,  int defaultReps,  double defaultWeight)?  $default,) {final _that = this;
switch (_that) {
case _WorkoutRoutineExercise() when $default != null:
return $default(_that.exerciseSnapshot,_that.defaultSets,_that.defaultReps,_that.defaultWeight);case _:
  return null;

}
}

}

/// @nodoc
@JsonSerializable()

class _WorkoutRoutineExercise extends WorkoutRoutineExercise {
  const _WorkoutRoutineExercise({required this.exerciseSnapshot, this.defaultSets = 3, this.defaultReps = 10, this.defaultWeight = 0}): super._();
  factory _WorkoutRoutineExercise.fromJson(Map<String, dynamic> json) => _$WorkoutRoutineExerciseFromJson(json);

@override final  ExerciseTemplate exerciseSnapshot;
@override@JsonKey() final  int defaultSets;
@override@JsonKey() final  int defaultReps;
@override@JsonKey() final  double defaultWeight;

/// Create a copy of WorkoutRoutineExercise
/// with the given fields replaced by the non-null parameter values.
@override @JsonKey(includeFromJson: false, includeToJson: false)
@pragma('vm:prefer-inline')
_$WorkoutRoutineExerciseCopyWith<_WorkoutRoutineExercise> get copyWith => __$WorkoutRoutineExerciseCopyWithImpl<_WorkoutRoutineExercise>(this, _$identity);

@override
Map<String, dynamic> toJson() {
  return _$WorkoutRoutineExerciseToJson(this, );
}

@override
bool operator ==(Object other) {
    return identical(this, other) || (other.runtimeType == runtimeType&&other is _WorkoutRoutineExercise&&(identical(other.exerciseSnapshot, exerciseSnapshot) || other.exerciseSnapshot == exerciseSnapshot)&&(identical(other.defaultSets, defaultSets) || other.defaultSets == defaultSets)&&(identical(other.defaultReps, defaultReps) || other.defaultReps == defaultReps)&&(identical(other.defaultWeight, defaultWeight) || other.defaultWeight == defaultWeight));
}

@JsonKey(includeFromJson: false, includeToJson: false)
@override
int get hashCode {
    return Object.hash(runtimeType,exerciseSnapshot,defaultSets,defaultReps,defaultWeight);
}

@override
String toString() {
    return 'WorkoutRoutineExercise(exerciseSnapshot: $exerciseSnapshot, defaultSets: $defaultSets, defaultReps: $defaultReps, defaultWeight: $defaultWeight)';
}


}

/// @nodoc
abstract mixin class _$WorkoutRoutineExerciseCopyWith<$Res> implements $WorkoutRoutineExerciseCopyWith<$Res> {
  factory _$WorkoutRoutineExerciseCopyWith(_WorkoutRoutineExercise value, $Res Function(_WorkoutRoutineExercise) _then) = __$WorkoutRoutineExerciseCopyWithImpl;
@override @useResult
$Res call({
 ExerciseTemplate exerciseSnapshot, int defaultSets, int defaultReps, double defaultWeight
});


@override $ExerciseTemplateCopyWith<$Res> get exerciseSnapshot;

}
/// @nodoc
class __$WorkoutRoutineExerciseCopyWithImpl<$Res>
    implements _$WorkoutRoutineExerciseCopyWith<$Res> {
  __$WorkoutRoutineExerciseCopyWithImpl(this._self, this._then);

  final _WorkoutRoutineExercise _self;
  final $Res Function(_WorkoutRoutineExercise) _then;

/// Create a copy of WorkoutRoutineExercise
/// with the given fields replaced by the non-null parameter values.
@override @pragma('vm:prefer-inline') $Res call({Object? exerciseSnapshot = null,Object? defaultSets = null,Object? defaultReps = null,Object? defaultWeight = null,}) {
  return _then(_WorkoutRoutineExercise(
exerciseSnapshot: null == exerciseSnapshot ? _self.exerciseSnapshot : exerciseSnapshot // ignore: cast_nullable_to_non_nullable
as ExerciseTemplate,defaultSets: null == defaultSets ? _self.defaultSets : defaultSets // ignore: cast_nullable_to_non_nullable
as int,defaultReps: null == defaultReps ? _self.defaultReps : defaultReps // ignore: cast_nullable_to_non_nullable
as int,defaultWeight: null == defaultWeight ? _self.defaultWeight : defaultWeight // ignore: cast_nullable_to_non_nullable
as double,
  ));
}

/// Create a copy of WorkoutRoutineExercise
/// with the given fields replaced by the non-null parameter values.
@override
@pragma('vm:prefer-inline')
$ExerciseTemplateCopyWith<$Res> get exerciseSnapshot {
  
  return $ExerciseTemplateCopyWith<$Res>(_self.exerciseSnapshot, (value) {
    return _then(_self.copyWith(exerciseSnapshot: value));
  });
}
}


/// @nodoc
mixin _$WorkoutRoutineTemplate {

 String get id; String get name; String? get sourceSessionId; List<WorkoutRoutineExercise> get exercises; DateTime get createdAt; DateTime get updatedAt; int get schemaVersion;
/// Create a copy of WorkoutRoutineTemplate
/// with the given fields replaced by the non-null parameter values.
@JsonKey(includeFromJson: false, includeToJson: false)
@pragma('vm:prefer-inline')
$WorkoutRoutineTemplateCopyWith<WorkoutRoutineTemplate> get copyWith => _$WorkoutRoutineTemplateCopyWithImpl<WorkoutRoutineTemplate>(this as WorkoutRoutineTemplate, _$identity);

  /// Serializes this WorkoutRoutineTemplate to a JSON map.
  Map<String, dynamic> toJson();


@override
bool operator ==(Object other) {
  final _this = this as WorkoutRoutineTemplate;
  return identical(this, other) || (other.runtimeType == runtimeType&&other is WorkoutRoutineTemplate&&(identical(other.id, _this.id) || other.id == _this.id)&&(identical(other.name, _this.name) || other.name == _this.name)&&(identical(other.sourceSessionId, _this.sourceSessionId) || other.sourceSessionId == _this.sourceSessionId)&&const DeepCollectionEquality().equals(other.exercises, _this.exercises)&&(identical(other.createdAt, _this.createdAt) || other.createdAt == _this.createdAt)&&(identical(other.updatedAt, _this.updatedAt) || other.updatedAt == _this.updatedAt)&&(identical(other.schemaVersion, _this.schemaVersion) || other.schemaVersion == _this.schemaVersion));
}

@JsonKey(includeFromJson: false, includeToJson: false)
@override
int get hashCode {
  final _this = this as WorkoutRoutineTemplate;
  return Object.hash(runtimeType,_this.id,_this.name,_this.sourceSessionId,const DeepCollectionEquality().hash(_this.exercises),_this.createdAt,_this.updatedAt,_this.schemaVersion);
}

@override
String toString() {
  final _this = this as WorkoutRoutineTemplate;
  return 'WorkoutRoutineTemplate(id: ${_this.id}, name: ${_this.name}, sourceSessionId: ${_this.sourceSessionId}, exercises: ${_this.exercises}, createdAt: ${_this.createdAt}, updatedAt: ${_this.updatedAt}, schemaVersion: ${_this.schemaVersion})';
}


}

/// @nodoc
abstract mixin class $WorkoutRoutineTemplateCopyWith<$Res>  {
  factory $WorkoutRoutineTemplateCopyWith(WorkoutRoutineTemplate value, $Res Function(WorkoutRoutineTemplate) _then) = _$WorkoutRoutineTemplateCopyWithImpl;
@useResult
$Res call({
 String id, String name, String? sourceSessionId, List<WorkoutRoutineExercise> exercises, DateTime createdAt, DateTime updatedAt, int schemaVersion
});




}
/// @nodoc
class _$WorkoutRoutineTemplateCopyWithImpl<$Res>
    implements $WorkoutRoutineTemplateCopyWith<$Res> {
  _$WorkoutRoutineTemplateCopyWithImpl(this._self, this._then);

  final WorkoutRoutineTemplate _self;
  final $Res Function(WorkoutRoutineTemplate) _then;

/// Create a copy of WorkoutRoutineTemplate
/// with the given fields replaced by the non-null parameter values.
@pragma('vm:prefer-inline') @override $Res call({Object? id = null,Object? name = null,Object? sourceSessionId = freezed,Object? exercises = null,Object? createdAt = null,Object? updatedAt = null,Object? schemaVersion = null,}) {
  return _then(WorkoutRoutineTemplate(
id: null == id ? _self.id : id // ignore: cast_nullable_to_non_nullable
as String,name: null == name ? _self.name : name // ignore: cast_nullable_to_non_nullable
as String,sourceSessionId: freezed == sourceSessionId ? _self.sourceSessionId : sourceSessionId // ignore: cast_nullable_to_non_nullable
as String?,exercises: null == exercises ? _self.exercises : exercises // ignore: cast_nullable_to_non_nullable
as List<WorkoutRoutineExercise>,createdAt: null == createdAt ? _self.createdAt : createdAt // ignore: cast_nullable_to_non_nullable
as DateTime,updatedAt: null == updatedAt ? _self.updatedAt : updatedAt // ignore: cast_nullable_to_non_nullable
as DateTime,schemaVersion: null == schemaVersion ? _self.schemaVersion : schemaVersion // ignore: cast_nullable_to_non_nullable
as int,
  ));
}

}


/// Adds pattern-matching-related methods to [WorkoutRoutineTemplate].
extension WorkoutRoutineTemplatePatterns on WorkoutRoutineTemplate {
/// A variant of `map` that fallback to returning `orElse`.
///
/// It is equivalent to doing:
/// ```dart
/// switch (sealedClass) {
///   case final Subclass value:
///     return ...;
///   case _:
///     return orElse();
/// }
/// ```

@optionalTypeArgs TResult maybeMap<TResult extends Object?>(TResult Function( _WorkoutRoutineTemplate value)?  $default,{required TResult orElse(),}){
final _that = this;
switch (_that) {
case _WorkoutRoutineTemplate() when $default != null:
return $default(_that);case _:
  return orElse();

}
}
/// A `switch`-like method, using callbacks.
///
/// Callbacks receives the raw object, upcasted.
/// It is equivalent to doing:
/// ```dart
/// switch (sealedClass) {
///   case final Subclass value:
///     return ...;
///   case final Subclass2 value:
///     return ...;
/// }
/// ```

@optionalTypeArgs TResult map<TResult extends Object?>(TResult Function( _WorkoutRoutineTemplate value)  $default,){
final _that = this;
switch (_that) {
case _WorkoutRoutineTemplate():
return $default(_that);case _:
  throw StateError('Unexpected subclass');

}
}
/// A variant of `map` that fallback to returning `null`.
///
/// It is equivalent to doing:
/// ```dart
/// switch (sealedClass) {
///   case final Subclass value:
///     return ...;
///   case _:
///     return null;
/// }
/// ```

@optionalTypeArgs TResult? mapOrNull<TResult extends Object?>(TResult? Function( _WorkoutRoutineTemplate value)?  $default,){
final _that = this;
switch (_that) {
case _WorkoutRoutineTemplate() when $default != null:
return $default(_that);case _:
  return null;

}
}
/// A variant of `when` that fallback to an `orElse` callback.
///
/// It is equivalent to doing:
/// ```dart
/// switch (sealedClass) {
///   case Subclass(:final field):
///     return ...;
///   case _:
///     return orElse();
/// }
/// ```

@optionalTypeArgs TResult maybeWhen<TResult extends Object?>(TResult Function( String id,  String name,  String? sourceSessionId,  List<WorkoutRoutineExercise> exercises,  DateTime createdAt,  DateTime updatedAt,  int schemaVersion)?  $default,{required TResult orElse(),}) {final _that = this;
switch (_that) {
case _WorkoutRoutineTemplate() when $default != null:
return $default(_that.id,_that.name,_that.sourceSessionId,_that.exercises,_that.createdAt,_that.updatedAt,_that.schemaVersion);case _:
  return orElse();

}
}
/// A `switch`-like method, using callbacks.
///
/// As opposed to `map`, this offers destructuring.
/// It is equivalent to doing:
/// ```dart
/// switch (sealedClass) {
///   case Subclass(:final field):
///     return ...;
///   case Subclass2(:final field2):
///     return ...;
/// }
/// ```

@optionalTypeArgs TResult when<TResult extends Object?>(TResult Function( String id,  String name,  String? sourceSessionId,  List<WorkoutRoutineExercise> exercises,  DateTime createdAt,  DateTime updatedAt,  int schemaVersion)  $default,) {final _that = this;
switch (_that) {
case _WorkoutRoutineTemplate():
return $default(_that.id,_that.name,_that.sourceSessionId,_that.exercises,_that.createdAt,_that.updatedAt,_that.schemaVersion);case _:
  throw StateError('Unexpected subclass');

}
}
/// A variant of `when` that fallback to returning `null`
///
/// It is equivalent to doing:
/// ```dart
/// switch (sealedClass) {
///   case Subclass(:final field):
///     return ...;
///   case _:
///     return null;
/// }
/// ```

@optionalTypeArgs TResult? whenOrNull<TResult extends Object?>(TResult? Function( String id,  String name,  String? sourceSessionId,  List<WorkoutRoutineExercise> exercises,  DateTime createdAt,  DateTime updatedAt,  int schemaVersion)?  $default,) {final _that = this;
switch (_that) {
case _WorkoutRoutineTemplate() when $default != null:
return $default(_that.id,_that.name,_that.sourceSessionId,_that.exercises,_that.createdAt,_that.updatedAt,_that.schemaVersion);case _:
  return null;

}
}

}

/// @nodoc
@JsonSerializable()

class _WorkoutRoutineTemplate extends WorkoutRoutineTemplate {
  const _WorkoutRoutineTemplate({required this.id, required this.name, this.sourceSessionId,  List<WorkoutRoutineExercise> exercises = const <WorkoutRoutineExercise>[], required this.createdAt, required this.updatedAt, this.schemaVersion = 1}): _exercises = exercises,super._();
  factory _WorkoutRoutineTemplate.fromJson(Map<String, dynamic> json) => _$WorkoutRoutineTemplateFromJson(json);

@override final  String id;
@override final  String name;
@override final  String? sourceSessionId;
 final  List<WorkoutRoutineExercise> _exercises;
@override@JsonKey() List<WorkoutRoutineExercise> get exercises {
  if (_exercises is EqualUnmodifiableListView) return _exercises;
  // ignore: implicit_dynamic_type
  return EqualUnmodifiableListView(_exercises);
}

@override final  DateTime createdAt;
@override final  DateTime updatedAt;
@override@JsonKey() final  int schemaVersion;

/// Create a copy of WorkoutRoutineTemplate
/// with the given fields replaced by the non-null parameter values.
@override @JsonKey(includeFromJson: false, includeToJson: false)
@pragma('vm:prefer-inline')
_$WorkoutRoutineTemplateCopyWith<_WorkoutRoutineTemplate> get copyWith => __$WorkoutRoutineTemplateCopyWithImpl<_WorkoutRoutineTemplate>(this, _$identity);

@override
Map<String, dynamic> toJson() {
  return _$WorkoutRoutineTemplateToJson(this, );
}

@override
bool operator ==(Object other) {
    return identical(this, other) || (other.runtimeType == runtimeType&&other is _WorkoutRoutineTemplate&&(identical(other.id, id) || other.id == id)&&(identical(other.name, name) || other.name == name)&&(identical(other.sourceSessionId, sourceSessionId) || other.sourceSessionId == sourceSessionId)&&const DeepCollectionEquality().equals(other.exercises, _exercises)&&(identical(other.createdAt, createdAt) || other.createdAt == createdAt)&&(identical(other.updatedAt, updatedAt) || other.updatedAt == updatedAt)&&(identical(other.schemaVersion, schemaVersion) || other.schemaVersion == schemaVersion));
}

@JsonKey(includeFromJson: false, includeToJson: false)
@override
int get hashCode {
    return Object.hash(runtimeType,id,name,sourceSessionId,const DeepCollectionEquality().hash(_exercises),createdAt,updatedAt,schemaVersion);
}

@override
String toString() {
    return 'WorkoutRoutineTemplate(id: $id, name: $name, sourceSessionId: $sourceSessionId, exercises: $exercises, createdAt: $createdAt, updatedAt: $updatedAt, schemaVersion: $schemaVersion)';
}


}

/// @nodoc
abstract mixin class _$WorkoutRoutineTemplateCopyWith<$Res> implements $WorkoutRoutineTemplateCopyWith<$Res> {
  factory _$WorkoutRoutineTemplateCopyWith(_WorkoutRoutineTemplate value, $Res Function(_WorkoutRoutineTemplate) _then) = __$WorkoutRoutineTemplateCopyWithImpl;
@override @useResult
$Res call({
 String id, String name, String? sourceSessionId, List<WorkoutRoutineExercise> exercises, DateTime createdAt, DateTime updatedAt, int schemaVersion
});




}
/// @nodoc
class __$WorkoutRoutineTemplateCopyWithImpl<$Res>
    implements _$WorkoutRoutineTemplateCopyWith<$Res> {
  __$WorkoutRoutineTemplateCopyWithImpl(this._self, this._then);

  final _WorkoutRoutineTemplate _self;
  final $Res Function(_WorkoutRoutineTemplate) _then;

/// Create a copy of WorkoutRoutineTemplate
/// with the given fields replaced by the non-null parameter values.
@override @pragma('vm:prefer-inline') $Res call({Object? id = null,Object? name = null,Object? sourceSessionId = freezed,Object? exercises = null,Object? createdAt = null,Object? updatedAt = null,Object? schemaVersion = null,}) {
  return _then(_WorkoutRoutineTemplate(
id: null == id ? _self.id : id // ignore: cast_nullable_to_non_nullable
as String,name: null == name ? _self.name : name // ignore: cast_nullable_to_non_nullable
as String,sourceSessionId: freezed == sourceSessionId ? _self.sourceSessionId : sourceSessionId // ignore: cast_nullable_to_non_nullable
as String?,exercises: null == exercises ? _self._exercises : exercises // ignore: cast_nullable_to_non_nullable
as List<WorkoutRoutineExercise>,createdAt: null == createdAt ? _self.createdAt : createdAt // ignore: cast_nullable_to_non_nullable
as DateTime,updatedAt: null == updatedAt ? _self.updatedAt : updatedAt // ignore: cast_nullable_to_non_nullable
as DateTime,schemaVersion: null == schemaVersion ? _self.schemaVersion : schemaVersion // ignore: cast_nullable_to_non_nullable
as int,
  ));
}


}

// dart format on
