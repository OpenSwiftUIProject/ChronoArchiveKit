#import <Foundation/Foundation.h>

NS_ASSUME_NONNULL_BEGIN

/// Callback invoked synchronously on a dedicated serial commit queue with the shell widget's template `.chrono-timeline` data.
/// Return a compiled `0xD1561A71` archive `NSData` to commit to the host promise descriptor, or `nil` to pass through the template archive unchanged.
typedef NSData * _Nullable (^CAKArchiveTransformBlock)(NSData *templateArchive, BOOL isPlaceholder, BOOL isPreview);

/// Callback invoked synchronously on the serial commit queue with a shell Live Activity's template `.activity-archive` data.
/// Return a compiled `0xD1561A71` `.activity-archive` `NSData` to commit to the host promise descriptor, or `nil` to pass through unchanged.
typedef NSData * _Nullable (^CAKActivityArchiveTransformBlock)(NSData *templateArchive);

/// Installs (or updates) the opt-in Widget Extension timeline/placeholder archive commit transform handler.
/// Unlike `+load` hooks, this function performs no runtime modifications until explicitly invoked by the extension.
/// Returns `YES` if the extension XPC server session hooks are active in the current process.
FOUNDATION_EXPORT BOOL CAKInstallArchiveTransformHandler(CAKArchiveTransformBlock _Nullable handler);

/// Installs (or updates) the opt-in Widget Extension Live Activity (`getActivitiesWithRequests:completion:`) archive commit transform handler.
/// Returns `YES` if the Live Activity XPC session hook is active in the current process.
FOUNDATION_EXPORT BOOL CAKInstallActivityArchiveTransformHandler(CAKActivityArchiveTransformBlock _Nullable handler);

/// Returns `YES` if the widget timeline archive commit hooks have been attached in the current extension process.
FOUNDATION_EXPORT BOOL CAKIsArchiveTransformInstalled(void);

/// Returns `YES` if the Live Activity archive commit hook has been attached in the current extension process.
FOUNDATION_EXPORT BOOL CAKIsActivityArchiveTransformInstalled(void);

/// Returns `YES` if a non-nil widget timeline transform handler closure is currently registered.
FOUNDATION_EXPORT BOOL CAKHasActiveArchiveTransformHandler(void);

/// Returns `YES` if a non-nil Live Activity transform handler closure is currently registered.
FOUNDATION_EXPORT BOOL CAKHasActiveActivityArchiveTransformHandler(void);

NS_ASSUME_NONNULL_END
