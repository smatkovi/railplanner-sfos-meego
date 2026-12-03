#pragma once
#include "jni.h"
JNIEnv *fakejni_env(void);
jstring fakejni_str(const char *s);
const char *fakejni_cstr(jstring s);
void fakejni_free(jstring s);
