#pragma once
#include <stddef.h>

#ifdef __OBJC__
#import <Foundation/Foundation.h>
NSString *MGMessage(NSString *key);
#endif

void mg_copy_message(char *buffer, size_t size, const char *key);
