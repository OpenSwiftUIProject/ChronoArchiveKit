#import <Foundation/Foundation.h>

NS_ASSUME_NONNULL_BEGIN

/// Callback invoked synchronously on a dedicated serial commit queue with the shell widget's template `.chrono-timeline` data.
/// Return a compiled `0xD1561A71` archive `NSData` to commit to the host promise descriptor, or `nil` to pass through the template archive unchanged.
typedef NSData * _Nullable (^CAKArchiveTransformBlock)(NSData *templateArchive, BOOL isPlaceholder, BOOL isPreview);

/// Installs (or updates) the opt-in Widget Extension archive commit transform handler.
/// Unlike `+load` hooks, this function performs no runtime modifications until explicitly invoked by the extension.
/// Returns `YES` if the extension XPC server session hooks are active in the current process.
FOUNDATION_EXPORT BOOL CAKInstallArchiveTransformHandler(CAKArchiveTransformBlock _Nullable handler);

/// Returns `YES` if the archive commit hooks have been attached in the current extension process.
FOUNDATION_EXPORT BOOL CAKIsArchiveTransformInstalled(void);

/// Returns `YES` if a non-nil transform handler closure is currently registered.
FOUNDATION_EXPORT BOOL CAKHasActiveArchiveTransformHandler(void);

NS_ASSUME_NONNULL_END
