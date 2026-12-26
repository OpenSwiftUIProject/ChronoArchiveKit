#import "ChronoArchiveExtensionObjC.h"

#import <fcntl.h>
#import <objc/runtime.h>
#import <os/lock.h>
#import <os/log.h>
#import <sys/stat.h>
#import <unistd.h>

extern void objc_storeStrong(void *location, id _Nullable value);

typedef void (^CAKChronoXPCCompletion)(id _Nullable error);

typedef void (*CAKGetTimelinesOriginalIMP)(id receiver,
                                           SEL selector,
                                           NSArray<id> *requests,
                                           BOOL isPreview,
                                           CAKChronoXPCCompletion completion);

typedef void (*CAKGetPlaceholdersOriginalIMP)(id receiver,
                                              SEL selector,
                                              NSArray<id> *requests,
                                              CAKChronoXPCCompletion completion);

typedef void (*CAKGetActivitiesOriginalIMP)(id receiver,
                                            SEL selector,
                                            NSArray<id> *requests,
                                            CAKChronoXPCCompletion completion);

static os_log_t CAKLog;
static dispatch_queue_t CAKCommitQueue;
static os_unfair_lock CAKHandlerLock = OS_UNFAIR_LOCK_INIT;
static CAKArchiveTransformBlock _Nullable CAKActiveHandler;
static CAKActivityArchiveTransformBlock _Nullable CAKActiveActivityHandler;

static CAKGetTimelinesOriginalIMP CAKOrigGetTimelines;
static CAKGetPlaceholdersOriginalIMP CAKOrigGetPlaceholders;
static CAKGetActivitiesOriginalIMP CAKOrigGetActivities;
static Ivar CAKTimelineFileHandleIvar;
static Ivar CAKPlaceholderFileHandleIvar;
static Ivar CAKActivityFileHandleIvar;
static BOOL CAKHooksAttached = NO;
static BOOL CAKActivityHookAttached = NO;

static CAKArchiveTransformBlock _Nullable CAKCopyActiveHandler(void) {
    os_unfair_lock_lock(&CAKHandlerLock);
    CAKArchiveTransformBlock block = [CAKActiveHandler copy];
    os_unfair_lock_unlock(&CAKHandlerLock);
    return block;
}

static CAKActivityArchiveTransformBlock _Nullable CAKCopyActiveActivityHandler(void) {
    os_unfair_lock_lock(&CAKHandlerLock);
    CAKActivityArchiveTransformBlock block = [CAKActiveActivityHandler copy];
    os_unfair_lock_unlock(&CAKHandlerLock);
    return block;
}

static NSData *_Nullable CAKReadAllBytesFromFD(int fd) {
    struct stat st = {0};
    if (fstat(fd, &st) != 0 || st.st_size <= 0) {
        return nil;
    }
    NSMutableData *data = [NSMutableData dataWithLength:(NSUInteger)st.st_size];
    size_t total = 0;
    while (total < (size_t)st.st_size) {
        ssize_t n = pread(fd, (uint8_t *)data.mutableBytes + total, (size_t)st.st_size - total, (off_t)total);
        if (n > 0) {
            total += (size_t)n;
            continue;
        }
        if (n < 0 && errno == EINTR) {
            continue;
        }
        return nil;
    }
    return data;
}

static BOOL CAKWriteAllBytesToFD(int fd, NSData *data) {
    if (ftruncate(fd, 0) != 0) {
        return NO;
    }
    size_t total = 0;
    while (total < data.length) {
        ssize_t n = pwrite(fd, (const uint8_t *)data.bytes + total, data.length - total, (off_t)total);
        if (n > 0) {
            total += (size_t)n;
            continue;
        }
        if (n < 0 && errno == EINTR) {
            continue;
        }
        return NO;
    }
    return fsync(fd) == 0;
}

@interface CAKCapturedPromise : NSObject
@property(nonatomic, readonly) int originalPromiseFD;
@property(nonatomic, readonly) int redirectReaderFD;
@property(nonatomic, strong, readonly) NSFileHandle *redirectWriterHandle;
- (nullable instancetype)initWithFileHandle:(NSFileHandle *)fileHandle;
- (nullable NSData *)readTemplateArchiveData;
- (BOOL)commitCompiledArchiveData:(NSData *)archiveData;
- (void)cleanup;
@end

@implementation CAKCapturedPromise {
    int _originalPromiseFD;
    int _redirectReaderFD;
    NSString *_tempPath;
}

- (nullable instancetype)initWithFileHandle:(NSFileHandle *)fileHandle {
    self = [super init];
    if (!self || !fileHandle) {
        return nil;
    }

    _originalPromiseFD = fcntl(fileHandle.fileDescriptor, F_DUPFD_CLOEXEC, 0);
    _redirectReaderFD = -1;

    char tmpl[PATH_MAX] = {0};
    snprintf(tmpl, sizeof(tmpl), "%s/cak-chrono-XXXXXX", NSTemporaryDirectory().fileSystemRepresentation);
    int writerFD = mkstemp(tmpl);
    if (writerFD >= 0) {
        _redirectReaderFD = fcntl(writerFD, F_DUPFD_CLOEXEC, 0);
        _tempPath = [NSString stringWithUTF8String:tmpl];
        _redirectWriterHandle = [[NSFileHandle alloc] initWithFileDescriptor:writerFD closeOnDealloc:YES];
    }

    if (_originalPromiseFD < 0 || _redirectReaderFD < 0 || _redirectWriterHandle == nil) {
        [self cleanup];
        return nil;
    }
    return self;
}

- (void)dealloc {
    [self cleanup];
}

- (nullable NSData *)readTemplateArchiveData {
    return CAKReadAllBytesFromFD(_redirectReaderFD);
}

- (BOOL)commitCompiledArchiveData:(NSData *)archiveData {
    if (_originalPromiseFD < 0 || archiveData.length == 0) {
        return NO;
    }
    return CAKWriteAllBytesToFD(_originalPromiseFD, archiveData);
}

- (void)cleanup {
    if (_originalPromiseFD >= 0) {
        close(_originalPromiseFD);
        _originalPromiseFD = -1;
    }
    if (_redirectReaderFD >= 0) {
        close(_redirectReaderFD);
        _redirectReaderFD = -1;
    }
    if (_tempPath.length > 0) {
        unlink(_tempPath.fileSystemRepresentation);
        _tempPath = nil;
    }
}

@end

static NSArray<CAKCapturedPromise *> *CAKCaptureRequests(NSArray<id> *requests, Ivar fileHandleIvar, BOOL hasActiveHandler) {
    NSMutableArray<CAKCapturedPromise *> *captures = [NSMutableArray arrayWithCapacity:requests.count];
    if (fileHandleIvar == NULL || !hasActiveHandler) {
        return captures;
    }
    ptrdiff_t offset = ivar_getOffset(fileHandleIvar);
    for (id req in requests) {
        NSFileHandle *fh = object_getIvar(req, fileHandleIvar);
        CAKCapturedPromise *cap = [[CAKCapturedPromise alloc] initWithFileHandle:fh];
        if (!cap) {
            continue;
        }
        void *slot = (uint8_t *)(__bridge void *)req + offset;
        objc_storeStrong(slot, cap.redirectWriterHandle);
        [captures addObject:cap];
    }
    return captures;
}

static void CAKProcessCapturesAsync(NSArray<CAKCapturedPromise *> *captures,
                                    BOOL isPlaceholder,
                                    BOOL isPreview,
                                    BOOL isLiveActivity,
                                    id _Nullable origError,
                                    CAKChronoXPCCompletion completion) {
    if (captures.count == 0) {
        completion(origError);
        return;
    }

    dispatch_async(CAKCommitQueue, ^{
        CAKArchiveTransformBlock widgetHandler = isLiveActivity ? nil : CAKCopyActiveHandler();
        CAKActivityArchiveTransformBlock activityHandler = isLiveActivity ? CAKCopyActiveActivityHandler() : nil;
        for (CAKCapturedPromise *cap in captures) {
            @autoreleasepool {
                NSData *templateArchive = [cap readTemplateArchiveData];
                if (!templateArchive) {
                    [cap cleanup];
                    continue;
                }
                NSData *compiled = nil;
                if (isLiveActivity) {
                    compiled = activityHandler ? activityHandler(templateArchive) : nil;
                } else {
                    compiled = widgetHandler ? widgetHandler(templateArchive, isPlaceholder, isPreview) : nil;
                }
                NSData *finalBytes = (compiled.length >= 24) ? compiled : templateArchive;
                BOOL ok = [cap commitCompiledArchiveData:finalBytes];
                os_log_debug(CAKLog,
                             "ChronoArchiveExtension committed archive (ok=%d bytes=%lu transformed=%d activity=%d placeholder=%d preview=%d)",
                             ok,
                             (unsigned long)finalBytes.length,
                             compiled != nil,
                             isLiveActivity,
                             isPlaceholder,
                             isPreview);
                [cap cleanup];
            }
        }
        dispatch_async(dispatch_get_global_queue(QOS_CLASS_USER_INITIATED, 0), ^{
            completion(origError);
        });
    });
}

static void CAKHookedGetTimelines(id receiver,
                                  SEL selector,
                                  NSArray<id> *requests,
                                  BOOL isPreview,
                                  CAKChronoXPCCompletion completion) {
    NSArray<CAKCapturedPromise *> *captures = CAKCaptureRequests(requests, CAKTimelineFileHandleIvar, CAKCopyActiveHandler() != nil);
    CAKOrigGetTimelines(receiver, selector, requests, isPreview, ^(id _Nullable error) {
        CAKProcessCapturesAsync(captures, NO, isPreview, NO, error, completion);
    });
}

static void CAKHookedGetPlaceholders(id receiver,
                                     SEL selector,
                                     NSArray<id> *requests,
                                     CAKChronoXPCCompletion completion) {
    NSArray<CAKCapturedPromise *> *captures = CAKCaptureRequests(requests, CAKPlaceholderFileHandleIvar, CAKCopyActiveHandler() != nil);
    CAKOrigGetPlaceholders(receiver, selector, requests, ^(id _Nullable error) {
        CAKProcessCapturesAsync(captures, YES, NO, NO, error, completion);
    });
}

static void CAKHookedGetActivities(id receiver,
                                   SEL selector,
                                   NSArray<id> *requests,
                                   CAKChronoXPCCompletion completion) {
    NSArray<CAKCapturedPromise *> *captures = CAKCaptureRequests(requests, CAKActivityFileHandleIvar, CAKCopyActiveActivityHandler() != nil);
    CAKOrigGetActivities(receiver, selector, requests, ^(id _Nullable error) {
        CAKProcessCapturesAsync(captures, NO, NO, YES, error, completion);
    });
}

static void CAKAttachHooksOnce(void) {
    static dispatch_once_t onceToken;
    dispatch_once(&onceToken, ^{
        CAKLog = os_log_create("org.openswiftuiproject.openswiftui.chronoarchivekit", "ExtensionRuntime");
        CAKCommitQueue = dispatch_queue_create("org.openswiftuiproject.openswiftui.chronoarchivekit.commit", DISPATCH_QUEUE_SERIAL);

        Class exportedClass = objc_getClass("_TtCC9WidgetKit24WidgetExtensionXPCServer14ExportedObject");
        if (!exportedClass) {
            return;
        }

        Class timelineReqClass = objc_getClass("_TtC9WidgetKit15TimelineRequest");
        Class placeholderReqClass = objc_getClass("_TtC9WidgetKit18PlaceholderRequest");
        Class activityReqClass = objc_getClass("_TtC9WidgetKit21ActivityWidgetRequest");

        if (timelineReqClass) {
            CAKTimelineFileHandleIvar = class_getInstanceVariable(timelineReqClass, "fileHandle");
        }
        if (placeholderReqClass) {
            CAKPlaceholderFileHandleIvar = class_getInstanceVariable(placeholderReqClass, "fileHandle");
        }
        if (activityReqClass) {
            CAKActivityFileHandleIvar = class_getInstanceVariable(activityReqClass, "fileHandle");
        }

        SEL timelinesSel = NSSelectorFromString(@"getTimelinesWithRequests:isPreview:completion:");
        Method timelinesMethod = class_getInstanceMethod(exportedClass, timelinesSel);
        if (timelinesMethod && CAKTimelineFileHandleIvar) {
            CAKOrigGetTimelines = (CAKGetTimelinesOriginalIMP)method_setImplementation(timelinesMethod, (IMP)CAKHookedGetTimelines);
        }

        SEL placeholdersSel = NSSelectorFromString(@"getPlaceholdersWithRequests:completion:");
        Method placeholdersMethod = class_getInstanceMethod(exportedClass, placeholdersSel);
        if (placeholdersMethod && CAKPlaceholderFileHandleIvar) {
            CAKOrigGetPlaceholders = (CAKGetPlaceholdersOriginalIMP)method_setImplementation(placeholdersMethod, (IMP)CAKHookedGetPlaceholders);
        }

        SEL activitiesSel = NSSelectorFromString(@"getActivitiesWithRequests:completion:");
        Method activitiesMethod = class_getInstanceMethod(exportedClass, activitiesSel);
        if (activitiesMethod && CAKActivityFileHandleIvar) {
            CAKOrigGetActivities = (CAKGetActivitiesOriginalIMP)method_setImplementation(activitiesMethod, (IMP)CAKHookedGetActivities);
        }

        CAKHooksAttached = (CAKOrigGetTimelines != NULL);
        CAKActivityHookAttached = (CAKOrigGetActivities != NULL);
    });
}

BOOL CAKInstallArchiveTransformHandler(CAKArchiveTransformBlock _Nullable handler) {
    os_unfair_lock_lock(&CAKHandlerLock);
    CAKActiveHandler = [handler copy];
    os_unfair_lock_unlock(&CAKHandlerLock);

    if (handler != nil) {
        CAKAttachHooksOnce();
    }
    return CAKHooksAttached;
}

BOOL CAKInstallActivityArchiveTransformHandler(CAKActivityArchiveTransformBlock _Nullable handler) {
    os_unfair_lock_lock(&CAKHandlerLock);
    CAKActiveActivityHandler = [handler copy];
    os_unfair_lock_unlock(&CAKHandlerLock);

    if (handler != nil) {
        CAKAttachHooksOnce();
    }
    return CAKActivityHookAttached;
}

BOOL CAKIsArchiveTransformInstalled(void) {
    return CAKHooksAttached;
}

BOOL CAKIsActivityArchiveTransformInstalled(void) {
    return CAKActivityHookAttached;
}

BOOL CAKHasActiveArchiveTransformHandler(void) {
    return CAKCopyActiveHandler() != nil;
}

BOOL CAKHasActiveActivityArchiveTransformHandler(void) {
    return CAKCopyActiveActivityHandler() != nil;
}
