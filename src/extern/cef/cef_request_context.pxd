# Copyright (c) 2013 CEF Python, see the Authors file.
# All rights reserved. Licensed under BSD 3-clause license.
# Project website: https://github.com/cztomczak/cefpython

from cef_ptr cimport CefRefPtr
# noinspection PyUnresolvedReferences
from cef_request_context_handler cimport CefRequestContextHandler
from cef_callback cimport CefCompletionCallback
from cef_cookie cimport CefCookieManager
from cef_types cimport CefRequestContextSettings

cdef extern from "include/cef_request_context.h":
    cdef cppclass CefRequestContext:
        @staticmethod
        CefRefPtr[CefRequestContext] GetGlobalContext()
        @staticmethod
        CefRefPtr[CefRequestContext] CreateContext(
                CefRefPtr[CefRequestContext] other,
                CefRefPtr[CefRequestContextHandler] handler)
        CefRefPtr[CefCookieManager] GetCookieManager(
                CefRefPtr[CefCompletionCallback] callback)

# CEF 147 的带 settings 的静态工厂也叫 CreateContext()，与上面的同名重载
# 混在一起会让 Cython 无法做静态调用（"not a static member"），这里用一段
# 内联 C++ 转发，把 CefRequestContextSettings 版本的入口单独暴露出来。
cdef extern from *:
    """
    #include "include/cef_request_context.h"
    static CefRefPtr<CefRequestContext> CefPythonCreateRequestContext(
            CefRequestContextSettings& settings,
            CefRefPtr<CefRequestContextHandler> handler) {
        return CefRequestContext::CreateContext(settings, handler);
    }
    """
    CefRefPtr[CefRequestContext] CefPythonCreateRequestContext(
            CefRequestContextSettings& settings,
            CefRefPtr[CefRequestContextHandler] handler)
