// GENERATED CODE - DO NOT MODIFY BY HAND
// coverage:ignore-file
// ignore_for_file: type=lint, type=warning, deprecated_member_use, deprecated_member_use_from_same_package
// ignore_for_file: unused_element, deprecated_member_use, deprecated_member_use_from_same_package, use_function_type_syntax_for_parameters, unnecessary_const, avoid_init_to_null, invalid_override_different_default_values_named, prefer_expression_function_bodies, annotate_overrides, invalid_annotation_target, unnecessary_question_mark

part of 'vault.dart';

// **************************************************************************
// FreezedGenerator
// **************************************************************************

// GENERATED CODE - DO NOT MODIFY BY HAND
// dart format off
T _$identity<T>(T value) => value;
/// @nodoc
mixin _$VaultStatus {





@override
bool operator ==(Object other) {
    return identical(this, other) || (other.runtimeType == runtimeType&&other is VaultStatus);
}


@override
int get hashCode => runtimeType.hashCode;

@override
String toString() {
    return 'VaultStatus()';
}


}

/// @nodoc
class $VaultStatusCopyWith<$Res>  {
$VaultStatusCopyWith(VaultStatus _, $Res Function(VaultStatus) __);
}


/// Adds pattern-matching-related methods to [VaultStatus].
extension VaultStatusPatterns on VaultStatus {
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

@optionalTypeArgs TResult maybeMap<TResult extends Object?>({TResult Function( VaultStatus_NotCreated value)?  notCreated,TResult Function( VaultStatus_Locked value)?  locked,required TResult orElse(),}){
final _that = this;
switch (_that) {
case VaultStatus_NotCreated() when notCreated != null:
return notCreated(_that);case VaultStatus_Locked() when locked != null:
return locked(_that);case _:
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

@optionalTypeArgs TResult map<TResult extends Object?>({required TResult Function( VaultStatus_NotCreated value)  notCreated,required TResult Function( VaultStatus_Locked value)  locked,}){
final _that = this;
switch (_that) {
case VaultStatus_NotCreated():
return notCreated(_that);case VaultStatus_Locked():
return locked(_that);}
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

@optionalTypeArgs TResult? mapOrNull<TResult extends Object?>({TResult? Function( VaultStatus_NotCreated value)?  notCreated,TResult? Function( VaultStatus_Locked value)?  locked,}){
final _that = this;
switch (_that) {
case VaultStatus_NotCreated() when notCreated != null:
return notCreated(_that);case VaultStatus_Locked() when locked != null:
return locked(_that);case _:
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

@optionalTypeArgs TResult maybeWhen<TResult extends Object?>({TResult Function()?  notCreated,TResult Function( SecretKind secretKind,  bool biometricEnabled)?  locked,required TResult orElse(),}) {final _that = this;
switch (_that) {
case VaultStatus_NotCreated() when notCreated != null:
return notCreated();case VaultStatus_Locked() when locked != null:
return locked(_that.secretKind,_that.biometricEnabled);case _:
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

@optionalTypeArgs TResult when<TResult extends Object?>({required TResult Function()  notCreated,required TResult Function( SecretKind secretKind,  bool biometricEnabled)  locked,}) {final _that = this;
switch (_that) {
case VaultStatus_NotCreated():
return notCreated();case VaultStatus_Locked():
return locked(_that.secretKind,_that.biometricEnabled);}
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

@optionalTypeArgs TResult? whenOrNull<TResult extends Object?>({TResult? Function()?  notCreated,TResult? Function( SecretKind secretKind,  bool biometricEnabled)?  locked,}) {final _that = this;
switch (_that) {
case VaultStatus_NotCreated() when notCreated != null:
return notCreated();case VaultStatus_Locked() when locked != null:
return locked(_that.secretKind,_that.biometricEnabled);case _:
  return null;

}
}

}

/// @nodoc


class VaultStatus_NotCreated extends VaultStatus {
  const VaultStatus_NotCreated(): super._();
  






@override
bool operator ==(Object other) {
    return identical(this, other) || (other.runtimeType == runtimeType&&other is VaultStatus_NotCreated);
}


@override
int get hashCode => runtimeType.hashCode;

@override
String toString() {
    return 'VaultStatus.notCreated()';
}


}




/// @nodoc


class VaultStatus_Locked extends VaultStatus {
  const VaultStatus_Locked({required this.secretKind, required this.biometricEnabled}): super._();
  

 final  SecretKind secretKind;
 final  bool biometricEnabled;

/// Create a copy of VaultStatus
/// with the given fields replaced by the non-null parameter values.
@JsonKey(includeFromJson: false, includeToJson: false)
@pragma('vm:prefer-inline')
$VaultStatus_LockedCopyWith<VaultStatus_Locked> get copyWith => _$VaultStatus_LockedCopyWithImpl<VaultStatus_Locked>(this, _$identity);



@override
bool operator ==(Object other) {
    return identical(this, other) || (other.runtimeType == runtimeType&&other is VaultStatus_Locked&&(identical(other.secretKind, secretKind) || other.secretKind == secretKind)&&(identical(other.biometricEnabled, biometricEnabled) || other.biometricEnabled == biometricEnabled));
}


@override
int get hashCode {
    return Object.hash(runtimeType,secretKind,biometricEnabled);
}

@override
String toString() {
    return 'VaultStatus.locked(secretKind: $secretKind, biometricEnabled: $biometricEnabled)';
}


}

/// @nodoc
abstract mixin class $VaultStatus_LockedCopyWith<$Res> implements $VaultStatusCopyWith<$Res> {
  factory $VaultStatus_LockedCopyWith(VaultStatus_Locked value, $Res Function(VaultStatus_Locked) _then) = _$VaultStatus_LockedCopyWithImpl;
@useResult
$Res call({
 SecretKind secretKind, bool biometricEnabled
});




}
/// @nodoc
class _$VaultStatus_LockedCopyWithImpl<$Res>
    implements $VaultStatus_LockedCopyWith<$Res> {
  _$VaultStatus_LockedCopyWithImpl(this._self, this._then);

  final VaultStatus_Locked _self;
  final $Res Function(VaultStatus_Locked) _then;

/// Create a copy of VaultStatus
/// with the given fields replaced by the non-null parameter values.
@pragma('vm:prefer-inline') $Res call({Object? secretKind = null,Object? biometricEnabled = null,}) {
  return _then(VaultStatus_Locked(
secretKind: null == secretKind ? _self.secretKind : secretKind // ignore: cast_nullable_to_non_nullable
as SecretKind,biometricEnabled: null == biometricEnabled ? _self.biometricEnabled : biometricEnabled // ignore: cast_nullable_to_non_nullable
as bool,
  ));
}


}

// dart format on
