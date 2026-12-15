#import "Settings/SGModPage.h"

// Only the Mod Settings root owns pull-to-search. Child settings pages retain their own headers.
@interface SGModSearchPage : SGModPage
@property (nonatomic, weak) SGModRow *modAnchor, *trailingModule;
@end
