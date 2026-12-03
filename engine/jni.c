// A tiny fake JNIEnv: enough for HAFAS's primitive/String JNI wrappers.
#include <stdio.h>
#include <stdlib.h>
#include <string.h>
#include "jni.h"
#include "fakejni.h"

struct fstr { char *utf; };

static void unimpl(int idx) { fprintf(stderr, "fakejni: unimplemented JNIEnv slot %d\n", idx); abort(); }
#define U(n) static void u##n(void) { unimpl(n); }
#define UL X(0)X(1)X(2)X(3)X(4)X(5)X(6)X(7)X(8)X(9)X(10)X(11)X(12)X(13)X(14)X(15)X(16)X(17)X(18)X(19)X(20)X(21)X(22)X(23)X(24)X(25)X(26)X(27)X(28)X(29)X(30)X(31)X(32)X(33)X(34)X(35)X(36)X(37)X(38)X(39)X(40)X(41)X(42)X(43)X(44)X(45)X(46)X(47)X(48)X(49)X(50)X(51)X(52)X(53)X(54)X(55)X(56)X(57)X(58)X(59)X(60)X(61)X(62)X(63)X(64)X(65)X(66)X(67)X(68)X(69)X(70)X(71)X(72)X(73)X(74)X(75)X(76)X(77)X(78)X(79)X(80)X(81)X(82)X(83)X(84)X(85)X(86)X(87)X(88)X(89)X(90)X(91)X(92)X(93)X(94)X(95)X(96)X(97)X(98)X(99)X(100)X(101)X(102)X(103)X(104)X(105)X(106)X(107)X(108)X(109)X(110)X(111)X(112)X(113)X(114)X(115)X(116)X(117)X(118)X(119)X(120)X(121)X(122)X(123)X(124)X(125)X(126)X(127)X(128)X(129)X(130)X(131)X(132)X(133)X(134)X(135)X(136)X(137)X(138)X(139)X(140)X(141)X(142)X(143)X(144)X(145)X(146)X(147)X(148)X(149)X(150)X(151)X(152)X(153)X(154)X(155)X(156)X(157)X(158)X(159)X(160)X(161)X(162)X(163)X(164)X(165)X(166)X(167)X(168)X(169)X(170)X(171)X(172)X(173)X(174)X(175)X(176)X(177)X(178)X(179)X(180)X(181)X(182)X(183)X(184)X(185)X(186)X(187)X(188)X(189)X(190)X(191)X(192)X(193)X(194)X(195)X(196)X(197)X(198)X(199)X(200)X(201)X(202)X(203)X(204)X(205)X(206)X(207)X(208)X(209)X(210)X(211)X(212)X(213)X(214)X(215)X(216)X(217)X(218)X(219)X(220)X(221)X(222)X(223)X(224)X(225)X(226)X(227)X(228)X(229)X(230)X(231)X(232)X(233)X(234)X(235)
#define X(n) U(n)
UL
#undef X

static jstring JNICALL NewStringUTF(JNIEnv *e, const char *s) { (void)e; struct fstr *f = malloc(sizeof *f); f->utf = strdup(s ? s : ""); return (jstring)f; }
static const char *JNICALL GetStringUTFChars(JNIEnv *e, jstring s, jboolean *c) { (void)e; if (c) *c = 0; return ((struct fstr *)s)->utf; }
static void JNICALL ReleaseStringUTFChars(JNIEnv *e, jstring s, const char *c) { (void)e; (void)s; (void)c; }
static jsize JNICALL GetStringUTFLength(JNIEnv *e, jstring s) { (void)e; return strlen(((struct fstr *)s)->utf); }
static jsize JNICALL GetStringLength(JNIEnv *e, jstring s) { (void)e; return strlen(((struct fstr *)s)->utf); } // ASCII approx
static void JNICALL DeleteLocalRef(JNIEnv *e, jobject o) { (void)e; (void)o; }
static jboolean JNICALL ExceptionCheck(JNIEnv *e) { (void)e; return 0; }
static jthrowable JNICALL ExceptionOccurred(JNIEnv *e) { (void)e; return NULL; }
static void JNICALL ExceptionClear(JNIEnv *e) { (void)e; }
static jclass JNICALL FindClass(JNIEnv *e, const char *n) { (void)e; if (getenv("HAFAS_LOG")) fprintf(stderr, "FindClass %s\n", n); return (jclass)strdup(n); }
static jint JNICALL ThrowNew(JNIEnv *e, jclass c, const char *m) { (void)e; fprintf(stderr, "Java exception %s: %s\n", (char *)c, m); return 0; }
static jint JNICALL EnsureLocalCapacity(JNIEnv *e, jint n) { (void)e; (void)n; return 0; }
static jint JNICALL PushLocalFrame(JNIEnv *e, jint n) { (void)e; (void)n; return 0; }
static jobject JNICALL PopLocalFrame(JNIEnv *e, jobject r) { (void)e; return r; }
static jobject JNICALL NewGlobalRef(JNIEnv *e, jobject o) { (void)e; return o; }
static void JNICALL DeleteGlobalRef(JNIEnv *e, jobject o) { (void)e; (void)o; }

// int[] arrays (used by a few request setters)
struct farr { jsize n; jint d[]; };
static jsize JNICALL GetArrayLength(JNIEnv *e, jarray a) { (void)e; return a ? ((struct farr *)a)->n : 0; }
static jint *JNICALL GetIntArrayElements(JNIEnv *e, jintArray a, jboolean *c) { (void)e; if (c) *c = 0; return ((struct farr *)a)->d; }
static void JNICALL ReleaseIntArrayElements(JNIEnv *e, jintArray a, jint *p, jint m) { (void)e; (void)a; (void)p; (void)m; }

static struct JNINativeInterface_ tbl;
static JNIEnv env_obj;

JNIEnv *fakejni_env(void) {
    void **slots = (void **)&tbl;
    int n = sizeof tbl / sizeof(void *);
    static void *us[] = {
#define X(k) (void *)u##k,
        UL
#undef X
    };
    for (int i = 0; i < n && i < (int)(sizeof us / sizeof *us); i++) slots[i] = us[i];
    tbl.NewStringUTF = NewStringUTF; tbl.GetStringUTFChars = GetStringUTFChars;
    tbl.ReleaseStringUTFChars = ReleaseStringUTFChars; tbl.GetStringUTFLength = GetStringUTFLength;
    tbl.GetStringLength = GetStringLength; tbl.DeleteLocalRef = DeleteLocalRef;
    tbl.ExceptionCheck = ExceptionCheck; tbl.ExceptionOccurred = ExceptionOccurred; tbl.ExceptionClear = ExceptionClear;
    tbl.FindClass = FindClass; tbl.ThrowNew = ThrowNew; tbl.EnsureLocalCapacity = EnsureLocalCapacity;
    tbl.PushLocalFrame = PushLocalFrame; tbl.PopLocalFrame = PopLocalFrame;
    tbl.NewGlobalRef = NewGlobalRef; tbl.DeleteGlobalRef = DeleteGlobalRef;
    tbl.GetArrayLength = GetArrayLength; tbl.GetIntArrayElements = GetIntArrayElements;
    tbl.ReleaseIntArrayElements = ReleaseIntArrayElements;
    env_obj = &tbl;
    return &env_obj;
}

jstring fakejni_str(const char *s) { return NewStringUTF(NULL, s); }
const char *fakejni_cstr(jstring s) { return s ? ((struct fstr *)s)->utf : NULL; }
void fakejni_free(jstring s) { if (s) { free(((struct fstr *)s)->utf); free(s); } }
