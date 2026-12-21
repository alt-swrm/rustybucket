// GENERATED CODE - DO NOT MODIFY BY HAND
// coverage:ignore-file
// ignore_for_file: type=lint, type=warning, deprecated_member_use, deprecated_member_use_from_same_package
// ignore_for_file: unused_element, deprecated_member_use, deprecated_member_use_from_same_package, use_function_type_syntax_for_parameters, unnecessary_const, avoid_init_to_null, invalid_override_different_default_values_named, prefer_expression_function_bodies, annotate_overrides, invalid_annotation_target, unnecessary_question_mark

part of 'error.dart';

// **************************************************************************
// FreezedGenerator
// **************************************************************************

// GENERATED CODE - DO NOT MODIFY BY HAND
// dart format off
T _$identity<T>(T value) => value;
/// @nodoc
mixin _$CoreError {





@override
bool operator ==(Object other) {
    return identical(this, other) || (other.runtimeType == runtimeType&&other is CoreError);
}


@override
int get hashCode => runtimeType.hashCode;

@override
String toString() {
    return 'CoreError()';
}


}

/// @nodoc
class $CoreErrorCopyWith<$Res>  {
$CoreErrorCopyWith(CoreError _, $Res Function(CoreError) __);
}


/// Adds pattern-matching-related methods to [CoreError].
extension CoreErrorPatterns on CoreError {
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

@optionalTypeArgs TResult maybeMap<TResult extends Object?>({TResult Function( CoreError_WrongCredentials value)?  wrongCredentials,TResult Function( CoreError_TooManyAttempts value)?  tooManyAttempts,TResult Function( CoreError_WeakSecret value)?  weakSecret,TResult Function( CoreError_VaultNotFound value)?  vaultNotFound,TResult Function( CoreError_VaultAlreadyExists value)?  vaultAlreadyExists,TResult Function( CoreError_VaultLocked value)?  vaultLocked,TResult Function( CoreError_CorruptKeyFile value)?  corruptKeyFile,TResult Function( CoreError_WrongKeyOrCorrupt value)?  wrongKeyOrCorrupt,TResult Function( CoreError_SchemaTooNew value)?  schemaTooNew,TResult Function( CoreError_NotFound value)?  notFound,TResult Function( CoreError_Invalid value)?  invalid,TResult Function( CoreError_Storage value)?  storage,TResult Function( CoreError_Io value)?  io,TResult Function( CoreError_Sync value)?  sync_,required TResult orElse(),}){
final _that = this;
switch (_that) {
case CoreError_WrongCredentials() when wrongCredentials != null:
return wrongCredentials(_that);case CoreError_TooManyAttempts() when tooManyAttempts != null:
return tooManyAttempts(_that);case CoreError_WeakSecret() when weakSecret != null:
return weakSecret(_that);case CoreError_VaultNotFound() when vaultNotFound != null:
return vaultNotFound(_that);case CoreError_VaultAlreadyExists() when vaultAlreadyExists != null:
return vaultAlreadyExists(_that);case CoreError_VaultLocked() when vaultLocked != null:
return vaultLocked(_that);case CoreError_CorruptKeyFile() when corruptKeyFile != null:
return corruptKeyFile(_that);case CoreError_WrongKeyOrCorrupt() when wrongKeyOrCorrupt != null:
return wrongKeyOrCorrupt(_that);case CoreError_SchemaTooNew() when schemaTooNew != null:
return schemaTooNew(_that);case CoreError_NotFound() when notFound != null:
return notFound(_that);case CoreError_Invalid() when invalid != null:
return invalid(_that);case CoreError_Storage() when storage != null:
return storage(_that);case CoreError_Io() when io != null:
return io(_that);case CoreError_Sync() when sync_ != null:
return sync_(_that);case _:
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

@optionalTypeArgs TResult map<TResult extends Object?>({required TResult Function( CoreError_WrongCredentials value)  wrongCredentials,required TResult Function( CoreError_TooManyAttempts value)  tooManyAttempts,required TResult Function( CoreError_WeakSecret value)  weakSecret,required TResult Function( CoreError_VaultNotFound value)  vaultNotFound,required TResult Function( CoreError_VaultAlreadyExists value)  vaultAlreadyExists,required TResult Function( CoreError_VaultLocked value)  vaultLocked,required TResult Function( CoreError_CorruptKeyFile value)  corruptKeyFile,required TResult Function( CoreError_WrongKeyOrCorrupt value)  wrongKeyOrCorrupt,required TResult Function( CoreError_SchemaTooNew value)  schemaTooNew,required TResult Function( CoreError_NotFound value)  notFound,required TResult Function( CoreError_Invalid value)  invalid,required TResult Function( CoreError_Storage value)  storage,required TResult Function( CoreError_Io value)  io,required TResult Function( CoreError_Sync value)  sync_,}){
final _that = this;
switch (_that) {
case CoreError_WrongCredentials():
return wrongCredentials(_that);case CoreError_TooManyAttempts():
return tooManyAttempts(_that);case CoreError_WeakSecret():
return weakSecret(_that);case CoreError_VaultNotFound():
return vaultNotFound(_that);case CoreError_VaultAlreadyExists():
return vaultAlreadyExists(_that);case CoreError_VaultLocked():
return vaultLocked(_that);case CoreError_CorruptKeyFile():
return corruptKeyFile(_that);case CoreError_WrongKeyOrCorrupt():
return wrongKeyOrCorrupt(_that);case CoreError_SchemaTooNew():
return schemaTooNew(_that);case CoreError_NotFound():
return notFound(_that);case CoreError_Invalid():
return invalid(_that);case CoreError_Storage():
return storage(_that);case CoreError_Io():
return io(_that);case CoreError_Sync():
return sync_(_that);}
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

@optionalTypeArgs TResult? mapOrNull<TResult extends Object?>({TResult? Function( CoreError_WrongCredentials value)?  wrongCredentials,TResult? Function( CoreError_TooManyAttempts value)?  tooManyAttempts,TResult? Function( CoreError_WeakSecret value)?  weakSecret,TResult? Function( CoreError_VaultNotFound value)?  vaultNotFound,TResult? Function( CoreError_VaultAlreadyExists value)?  vaultAlreadyExists,TResult? Function( CoreError_VaultLocked value)?  vaultLocked,TResult? Function( CoreError_CorruptKeyFile value)?  corruptKeyFile,TResult? Function( CoreError_WrongKeyOrCorrupt value)?  wrongKeyOrCorrupt,TResult? Function( CoreError_SchemaTooNew value)?  schemaTooNew,TResult? Function( CoreError_NotFound value)?  notFound,TResult? Function( CoreError_Invalid value)?  invalid,TResult? Function( CoreError_Storage value)?  storage,TResult? Function( CoreError_Io value)?  io,TResult? Function( CoreError_Sync value)?  sync_,}){
final _that = this;
switch (_that) {
case CoreError_WrongCredentials() when wrongCredentials != null:
return wrongCredentials(_that);case CoreError_TooManyAttempts() when tooManyAttempts != null:
return tooManyAttempts(_that);case CoreError_WeakSecret() when weakSecret != null:
return weakSecret(_that);case CoreError_VaultNotFound() when vaultNotFound != null:
return vaultNotFound(_that);case CoreError_VaultAlreadyExists() when vaultAlreadyExists != null:
return vaultAlreadyExists(_that);case CoreError_VaultLocked() when vaultLocked != null:
return vaultLocked(_that);case CoreError_CorruptKeyFile() when corruptKeyFile != null:
return corruptKeyFile(_that);case CoreError_WrongKeyOrCorrupt() when wrongKeyOrCorrupt != null:
return wrongKeyOrCorrupt(_that);case CoreError_SchemaTooNew() when schemaTooNew != null:
return schemaTooNew(_that);case CoreError_NotFound() when notFound != null:
return notFound(_that);case CoreError_Invalid() when invalid != null:
return invalid(_that);case CoreError_Storage() when storage != null:
return storage(_that);case CoreError_Io() when io != null:
return io(_that);case CoreError_Sync() when sync_ != null:
return sync_(_that);case _:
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

@optionalTypeArgs TResult maybeWhen<TResult extends Object?>({TResult Function()?  wrongCredentials,TResult Function( BigInt retryAfterSecs)?  tooManyAttempts,TResult Function()?  weakSecret,TResult Function()?  vaultNotFound,TResult Function()?  vaultAlreadyExists,TResult Function()?  vaultLocked,TResult Function()?  corruptKeyFile,TResult Function()?  wrongKeyOrCorrupt,TResult Function( int found,  int supported)?  schemaTooNew,TResult Function()?  notFound,TResult Function( InvalidReason field0)?  invalid,TResult Function( String field0)?  storage,TResult Function( String field0)?  io,TResult Function( String code)?  sync_,required TResult orElse(),}) {final _that = this;
switch (_that) {
case CoreError_WrongCredentials() when wrongCredentials != null:
return wrongCredentials();case CoreError_TooManyAttempts() when tooManyAttempts != null:
return tooManyAttempts(_that.retryAfterSecs);case CoreError_WeakSecret() when weakSecret != null:
return weakSecret();case CoreError_VaultNotFound() when vaultNotFound != null:
return vaultNotFound();case CoreError_VaultAlreadyExists() when vaultAlreadyExists != null:
return vaultAlreadyExists();case CoreError_VaultLocked() when vaultLocked != null:
return vaultLocked();case CoreError_CorruptKeyFile() when corruptKeyFile != null:
return corruptKeyFile();case CoreError_WrongKeyOrCorrupt() when wrongKeyOrCorrupt != null:
return wrongKeyOrCorrupt();case CoreError_SchemaTooNew() when schemaTooNew != null:
return schemaTooNew(_that.found,_that.supported);case CoreError_NotFound() when notFound != null:
return notFound();case CoreError_Invalid() when invalid != null:
return invalid(_that.field0);case CoreError_Storage() when storage != null:
return storage(_that.field0);case CoreError_Io() when io != null:
return io(_that.field0);case CoreError_Sync() when sync_ != null:
return sync_(_that.code);case _:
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

@optionalTypeArgs TResult when<TResult extends Object?>({required TResult Function()  wrongCredentials,required TResult Function( BigInt retryAfterSecs)  tooManyAttempts,required TResult Function()  weakSecret,required TResult Function()  vaultNotFound,required TResult Function()  vaultAlreadyExists,required TResult Function()  vaultLocked,required TResult Function()  corruptKeyFile,required TResult Function()  wrongKeyOrCorrupt,required TResult Function( int found,  int supported)  schemaTooNew,required TResult Function()  notFound,required TResult Function( InvalidReason field0)  invalid,required TResult Function( String field0)  storage,required TResult Function( String field0)  io,required TResult Function( String code)  sync_,}) {final _that = this;
switch (_that) {
case CoreError_WrongCredentials():
return wrongCredentials();case CoreError_TooManyAttempts():
return tooManyAttempts(_that.retryAfterSecs);case CoreError_WeakSecret():
return weakSecret();case CoreError_VaultNotFound():
return vaultNotFound();case CoreError_VaultAlreadyExists():
return vaultAlreadyExists();case CoreError_VaultLocked():
return vaultLocked();case CoreError_CorruptKeyFile():
return corruptKeyFile();case CoreError_WrongKeyOrCorrupt():
return wrongKeyOrCorrupt();case CoreError_SchemaTooNew():
return schemaTooNew(_that.found,_that.supported);case CoreError_NotFound():
return notFound();case CoreError_Invalid():
return invalid(_that.field0);case CoreError_Storage():
return storage(_that.field0);case CoreError_Io():
return io(_that.field0);case CoreError_Sync():
return sync_(_that.code);}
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

@optionalTypeArgs TResult? whenOrNull<TResult extends Object?>({TResult? Function()?  wrongCredentials,TResult? Function( BigInt retryAfterSecs)?  tooManyAttempts,TResult? Function()?  weakSecret,TResult? Function()?  vaultNotFound,TResult? Function()?  vaultAlreadyExists,TResult? Function()?  vaultLocked,TResult? Function()?  corruptKeyFile,TResult? Function()?  wrongKeyOrCorrupt,TResult? Function( int found,  int supported)?  schemaTooNew,TResult? Function()?  notFound,TResult? Function( InvalidReason field0)?  invalid,TResult? Function( String field0)?  storage,TResult? Function( String field0)?  io,TResult? Function( String code)?  sync_,}) {final _that = this;
switch (_that) {
case CoreError_WrongCredentials() when wrongCredentials != null:
return wrongCredentials();case CoreError_TooManyAttempts() when tooManyAttempts != null:
return tooManyAttempts(_that.retryAfterSecs);case CoreError_WeakSecret() when weakSecret != null:
return weakSecret();case CoreError_VaultNotFound() when vaultNotFound != null:
return vaultNotFound();case CoreError_VaultAlreadyExists() when vaultAlreadyExists != null:
return vaultAlreadyExists();case CoreError_VaultLocked() when vaultLocked != null:
return vaultLocked();case CoreError_CorruptKeyFile() when corruptKeyFile != null:
return corruptKeyFile();case CoreError_WrongKeyOrCorrupt() when wrongKeyOrCorrupt != null:
return wrongKeyOrCorrupt();case CoreError_SchemaTooNew() when schemaTooNew != null:
return schemaTooNew(_that.found,_that.supported);case CoreError_NotFound() when notFound != null:
return notFound();case CoreError_Invalid() when invalid != null:
return invalid(_that.field0);case CoreError_Storage() when storage != null:
return storage(_that.field0);case CoreError_Io() when io != null:
return io(_that.field0);case CoreError_Sync() when sync_ != null:
return sync_(_that.code);case _:
  return null;

}
}

}

/// @nodoc


class CoreError_WrongCredentials extends CoreError {
  const CoreError_WrongCredentials(): super._();
  






@override
bool operator ==(Object other) {
    return identical(this, other) || (other.runtimeType == runtimeType&&other is CoreError_WrongCredentials);
}


@override
int get hashCode => runtimeType.hashCode;

@override
String toString() {
    return 'CoreError.wrongCredentials()';
}


}




/// @nodoc


class CoreError_TooManyAttempts extends CoreError {
  const CoreError_TooManyAttempts({required this.retryAfterSecs}): super._();
  

 final  BigInt retryAfterSecs;

/// Create a copy of CoreError
/// with the given fields replaced by the non-null parameter values.
@JsonKey(includeFromJson: false, includeToJson: false)
@pragma('vm:prefer-inline')
$CoreError_TooManyAttemptsCopyWith<CoreError_TooManyAttempts> get copyWith => _$CoreError_TooManyAttemptsCopyWithImpl<CoreError_TooManyAttempts>(this, _$identity);



@override
bool operator ==(Object other) {
    return identical(this, other) || (other.runtimeType == runtimeType&&other is CoreError_TooManyAttempts&&(identical(other.retryAfterSecs, retryAfterSecs) || other.retryAfterSecs == retryAfterSecs));
}


@override
int get hashCode {
    return Object.hash(runtimeType,retryAfterSecs);
}

@override
String toString() {
    return 'CoreError.tooManyAttempts(retryAfterSecs: $retryAfterSecs)';
}


}

/// @nodoc
abstract mixin class $CoreError_TooManyAttemptsCopyWith<$Res> implements $CoreErrorCopyWith<$Res> {
  factory $CoreError_TooManyAttemptsCopyWith(CoreError_TooManyAttempts value, $Res Function(CoreError_TooManyAttempts) _then) = _$CoreError_TooManyAttemptsCopyWithImpl;
@useResult
$Res call({
 BigInt retryAfterSecs
});




}
/// @nodoc
class _$CoreError_TooManyAttemptsCopyWithImpl<$Res>
    implements $CoreError_TooManyAttemptsCopyWith<$Res> {
  _$CoreError_TooManyAttemptsCopyWithImpl(this._self, this._then);

  final CoreError_TooManyAttempts _self;
  final $Res Function(CoreError_TooManyAttempts) _then;

/// Create a copy of CoreError
/// with the given fields replaced by the non-null parameter values.
@pragma('vm:prefer-inline') $Res call({Object? retryAfterSecs = null,}) {
  return _then(CoreError_TooManyAttempts(
retryAfterSecs: null == retryAfterSecs ? _self.retryAfterSecs : retryAfterSecs // ignore: cast_nullable_to_non_nullable
as BigInt,
  ));
}


}

/// @nodoc


class CoreError_WeakSecret extends CoreError {
  const CoreError_WeakSecret(): super._();
  






@override
bool operator ==(Object other) {
    return identical(this, other) || (other.runtimeType == runtimeType&&other is CoreError_WeakSecret);
}


@override
int get hashCode => runtimeType.hashCode;

@override
String toString() {
    return 'CoreError.weakSecret()';
}


}




/// @nodoc


class CoreError_VaultNotFound extends CoreError {
  const CoreError_VaultNotFound(): super._();
  






@override
bool operator ==(Object other) {
    return identical(this, other) || (other.runtimeType == runtimeType&&other is CoreError_VaultNotFound);
}


@override
int get hashCode => runtimeType.hashCode;

@override
String toString() {
    return 'CoreError.vaultNotFound()';
}


}




/// @nodoc


class CoreError_VaultAlreadyExists extends CoreError {
  const CoreError_VaultAlreadyExists(): super._();
  






@override
bool operator ==(Object other) {
    return identical(this, other) || (other.runtimeType == runtimeType&&other is CoreError_VaultAlreadyExists);
}


@override
int get hashCode => runtimeType.hashCode;

@override
String toString() {
    return 'CoreError.vaultAlreadyExists()';
}


}




/// @nodoc


class CoreError_VaultLocked extends CoreError {
  const CoreError_VaultLocked(): super._();
  






@override
bool operator ==(Object other) {
    return identical(this, other) || (other.runtimeType == runtimeType&&other is CoreError_VaultLocked);
}


@override
int get hashCode => runtimeType.hashCode;

@override
String toString() {
    return 'CoreError.vaultLocked()';
}


}




/// @nodoc


class CoreError_CorruptKeyFile extends CoreError {
  const CoreError_CorruptKeyFile(): super._();
  






@override
bool operator ==(Object other) {
    return identical(this, other) || (other.runtimeType == runtimeType&&other is CoreError_CorruptKeyFile);
}


@override
int get hashCode => runtimeType.hashCode;

@override
String toString() {
    return 'CoreError.corruptKeyFile()';
}


}




/// @nodoc


class CoreError_WrongKeyOrCorrupt extends CoreError {
  const CoreError_WrongKeyOrCorrupt(): super._();
  






@override
bool operator ==(Object other) {
    return identical(this, other) || (other.runtimeType == runtimeType&&other is CoreError_WrongKeyOrCorrupt);
}


@override
int get hashCode => runtimeType.hashCode;

@override
String toString() {
    return 'CoreError.wrongKeyOrCorrupt()';
}


}




/// @nodoc


class CoreError_SchemaTooNew extends CoreError {
  const CoreError_SchemaTooNew({required this.found, required this.supported}): super._();
  

 final  int found;
 final  int supported;

/// Create a copy of CoreError
/// with the given fields replaced by the non-null parameter values.
@JsonKey(includeFromJson: false, includeToJson: false)
@pragma('vm:prefer-inline')
$CoreError_SchemaTooNewCopyWith<CoreError_SchemaTooNew> get copyWith => _$CoreError_SchemaTooNewCopyWithImpl<CoreError_SchemaTooNew>(this, _$identity);



@override
bool operator ==(Object other) {
    return identical(this, other) || (other.runtimeType == runtimeType&&other is CoreError_SchemaTooNew&&(identical(other.found, found) || other.found == found)&&(identical(other.supported, supported) || other.supported == supported));
}


@override
int get hashCode {
    return Object.hash(runtimeType,found,supported);
}

@override
String toString() {
    return 'CoreError.schemaTooNew(found: $found, supported: $supported)';
}


}

/// @nodoc
abstract mixin class $CoreError_SchemaTooNewCopyWith<$Res> implements $CoreErrorCopyWith<$Res> {
  factory $CoreError_SchemaTooNewCopyWith(CoreError_SchemaTooNew value, $Res Function(CoreError_SchemaTooNew) _then) = _$CoreError_SchemaTooNewCopyWithImpl;
@useResult
$Res call({
 int found, int supported
});




}
/// @nodoc
class _$CoreError_SchemaTooNewCopyWithImpl<$Res>
    implements $CoreError_SchemaTooNewCopyWith<$Res> {
  _$CoreError_SchemaTooNewCopyWithImpl(this._self, this._then);

  final CoreError_SchemaTooNew _self;
  final $Res Function(CoreError_SchemaTooNew) _then;

/// Create a copy of CoreError
/// with the given fields replaced by the non-null parameter values.
@pragma('vm:prefer-inline') $Res call({Object? found = null,Object? supported = null,}) {
  return _then(CoreError_SchemaTooNew(
found: null == found ? _self.found : found // ignore: cast_nullable_to_non_nullable
as int,supported: null == supported ? _self.supported : supported // ignore: cast_nullable_to_non_nullable
as int,
  ));
}


}

/// @nodoc


class CoreError_NotFound extends CoreError {
  const CoreError_NotFound(): super._();
  






@override
bool operator ==(Object other) {
    return identical(this, other) || (other.runtimeType == runtimeType&&other is CoreError_NotFound);
}


@override
int get hashCode => runtimeType.hashCode;

@override
String toString() {
    return 'CoreError.notFound()';
}


}




/// @nodoc


class CoreError_Invalid extends CoreError {
  const CoreError_Invalid(this.field0): super._();
  

 final  InvalidReason field0;

/// Create a copy of CoreError
/// with the given fields replaced by the non-null parameter values.
@JsonKey(includeFromJson: false, includeToJson: false)
@pragma('vm:prefer-inline')
$CoreError_InvalidCopyWith<CoreError_Invalid> get copyWith => _$CoreError_InvalidCopyWithImpl<CoreError_Invalid>(this, _$identity);



@override
bool operator ==(Object other) {
    return identical(this, other) || (other.runtimeType == runtimeType&&other is CoreError_Invalid&&(identical(other.field0, field0) || other.field0 == field0));
}


@override
int get hashCode {
    return Object.hash(runtimeType,field0);
}

@override
String toString() {
    return 'CoreError.invalid(field0: $field0)';
}


}

/// @nodoc
abstract mixin class $CoreError_InvalidCopyWith<$Res> implements $CoreErrorCopyWith<$Res> {
  factory $CoreError_InvalidCopyWith(CoreError_Invalid value, $Res Function(CoreError_Invalid) _then) = _$CoreError_InvalidCopyWithImpl;
@useResult
$Res call({
 InvalidReason field0
});




}
/// @nodoc
class _$CoreError_InvalidCopyWithImpl<$Res>
    implements $CoreError_InvalidCopyWith<$Res> {
  _$CoreError_InvalidCopyWithImpl(this._self, this._then);

  final CoreError_Invalid _self;
  final $Res Function(CoreError_Invalid) _then;

/// Create a copy of CoreError
/// with the given fields replaced by the non-null parameter values.
@pragma('vm:prefer-inline') $Res call({Object? field0 = null,}) {
  return _then(CoreError_Invalid(
null == field0 ? _self.field0 : field0 // ignore: cast_nullable_to_non_nullable
as InvalidReason,
  ));
}


}

/// @nodoc


class CoreError_Storage extends CoreError {
  const CoreError_Storage(this.field0): super._();
  

 final  String field0;

/// Create a copy of CoreError
/// with the given fields replaced by the non-null parameter values.
@JsonKey(includeFromJson: false, includeToJson: false)
@pragma('vm:prefer-inline')
$CoreError_StorageCopyWith<CoreError_Storage> get copyWith => _$CoreError_StorageCopyWithImpl<CoreError_Storage>(this, _$identity);



@override
bool operator ==(Object other) {
    return identical(this, other) || (other.runtimeType == runtimeType&&other is CoreError_Storage&&(identical(other.field0, field0) || other.field0 == field0));
}


@override
int get hashCode {
    return Object.hash(runtimeType,field0);
}

@override
String toString() {
    return 'CoreError.storage(field0: $field0)';
}


}

/// @nodoc
abstract mixin class $CoreError_StorageCopyWith<$Res> implements $CoreErrorCopyWith<$Res> {
  factory $CoreError_StorageCopyWith(CoreError_Storage value, $Res Function(CoreError_Storage) _then) = _$CoreError_StorageCopyWithImpl;
@useResult
$Res call({
 String field0
});




}
/// @nodoc
class _$CoreError_StorageCopyWithImpl<$Res>
    implements $CoreError_StorageCopyWith<$Res> {
  _$CoreError_StorageCopyWithImpl(this._self, this._then);

  final CoreError_Storage _self;
  final $Res Function(CoreError_Storage) _then;

/// Create a copy of CoreError
/// with the given fields replaced by the non-null parameter values.
@pragma('vm:prefer-inline') $Res call({Object? field0 = null,}) {
  return _then(CoreError_Storage(
null == field0 ? _self.field0 : field0 // ignore: cast_nullable_to_non_nullable
as String,
  ));
}


}

/// @nodoc


class CoreError_Io extends CoreError {
  const CoreError_Io(this.field0): super._();
  

 final  String field0;

/// Create a copy of CoreError
/// with the given fields replaced by the non-null parameter values.
@JsonKey(includeFromJson: false, includeToJson: false)
@pragma('vm:prefer-inline')
$CoreError_IoCopyWith<CoreError_Io> get copyWith => _$CoreError_IoCopyWithImpl<CoreError_Io>(this, _$identity);



@override
bool operator ==(Object other) {
    return identical(this, other) || (other.runtimeType == runtimeType&&other is CoreError_Io&&(identical(other.field0, field0) || other.field0 == field0));
}


@override
int get hashCode {
    return Object.hash(runtimeType,field0);
}

@override
String toString() {
    return 'CoreError.io(field0: $field0)';
}


}

/// @nodoc
abstract mixin class $CoreError_IoCopyWith<$Res> implements $CoreErrorCopyWith<$Res> {
  factory $CoreError_IoCopyWith(CoreError_Io value, $Res Function(CoreError_Io) _then) = _$CoreError_IoCopyWithImpl;
@useResult
$Res call({
 String field0
});




}
/// @nodoc
class _$CoreError_IoCopyWithImpl<$Res>
    implements $CoreError_IoCopyWith<$Res> {
  _$CoreError_IoCopyWithImpl(this._self, this._then);

  final CoreError_Io _self;
  final $Res Function(CoreError_Io) _then;

/// Create a copy of CoreError
/// with the given fields replaced by the non-null parameter values.
@pragma('vm:prefer-inline') $Res call({Object? field0 = null,}) {
  return _then(CoreError_Io(
null == field0 ? _self.field0 : field0 // ignore: cast_nullable_to_non_nullable
as String,
  ));
}


}

/// @nodoc


class CoreError_Sync extends CoreError {
  const CoreError_Sync({required this.code}): super._();
  

 final  String code;

/// Create a copy of CoreError
/// with the given fields replaced by the non-null parameter values.
@JsonKey(includeFromJson: false, includeToJson: false)
@pragma('vm:prefer-inline')
$CoreError_SyncCopyWith<CoreError_Sync> get copyWith => _$CoreError_SyncCopyWithImpl<CoreError_Sync>(this, _$identity);



@override
bool operator ==(Object other) {
    return identical(this, other) || (other.runtimeType == runtimeType&&other is CoreError_Sync&&(identical(other.code, code) || other.code == code));
}


@override
int get hashCode {
    return Object.hash(runtimeType,code);
}

@override
String toString() {
    return 'CoreError.sync_(code: $code)';
}


}

/// @nodoc
abstract mixin class $CoreError_SyncCopyWith<$Res> implements $CoreErrorCopyWith<$Res> {
  factory $CoreError_SyncCopyWith(CoreError_Sync value, $Res Function(CoreError_Sync) _then) = _$CoreError_SyncCopyWithImpl;
@useResult
$Res call({
 String code
});




}
/// @nodoc
class _$CoreError_SyncCopyWithImpl<$Res>
    implements $CoreError_SyncCopyWith<$Res> {
  _$CoreError_SyncCopyWithImpl(this._self, this._then);

  final CoreError_Sync _self;
  final $Res Function(CoreError_Sync) _then;

/// Create a copy of CoreError
/// with the given fields replaced by the non-null parameter values.
@pragma('vm:prefer-inline') $Res call({Object? code = null,}) {
  return _then(CoreError_Sync(
code: null == code ? _self.code : code // ignore: cast_nullable_to_non_nullable
as String,
  ));
}


}

// dart format on
