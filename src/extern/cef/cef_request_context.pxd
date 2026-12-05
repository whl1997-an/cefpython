# Copyright (c) 2013 CEF Python, see the Authors file.
# All rights reserved. Licensed under BSD 3-clause license.
# Project website: https://github.com/cztomczak/cefpython

from libcpp cimport bool as cpp_bool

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

# CEF 147 里带 settings 的静态工厂也叫 CreateContext()，与上面的同名重载
# 混在一起会让 Cython 无法做静态调用（"not a static member"），所以这里用
# 一段内联 C++ 转发，把 CefRequestContextSettings 版本的入口单独暴露出来。
#
# 另外 CreateContext(settings) 只做**异步**初始化：profile 目录要等
# ProfileManager::CreateProfileAsync 的回调才就绪，而
# CefBrowserHost::CreateBrowserSync 内部要求 context 已初始化
# （CefRequestContextImpl::VerifyBrowserContext），否则直接返回 NULL。
# 所以这里用 OnRequestContextInitialized 记下完成标记，并在返回前泵消息循环
# 等待就绪，让 cefpython 的同步 API 仍然能拿到可用的 context。
cdef extern from *:
    """
    #include <chrono>
    #include <thread>

    #include "include/cef_app.h"
    #include "include/cef_request_context.h"

    class CefPythonContextHandler : public CefRequestContextHandler {
     public:
      explicit CefPythonContextHandler(
              CefRefPtr<CefRequestContextHandler> inner) : inner_(inner) {}

      void OnRequestContextInitialized(
              CefRefPtr<CefRequestContext> context) override {
        initialized_ = true;
        if (inner_.get()) {
          inner_->OnRequestContextInitialized(context);
        }
      }

      CefRefPtr<CefRequestContextHandler> inner_;
      bool initialized_ = false;

      IMPLEMENT_REFCOUNTING(CefPythonContextHandler);
    };

    static CefRefPtr<CefRequestContext> CefPythonCreateRequestContext(
            CefRequestContextSettings& settings,
            CefRefPtr<CefRequestContextHandler> handler,
            CefRefPtr<CefPythonContextHandler>& out_handler,
            int timeout_ms) {
      CefRefPtr<CefPythonContextHandler> wait_handler(
              new CefPythonContextHandler(handler));
      out_handler = wait_handler;
      CefRefPtr<CefRequestContext> context =
              CefRequestContext::CreateContext(settings, wait_handler);
      if (!context.get()) {
        return context;
      }
      int waited = 0;
      while (!wait_handler->initialized_ && waited < timeout_ms) {
        CefDoMessageLoopWork();
        std::this_thread::sleep_for(std::chrono::milliseconds(5));
        waited += 5;
      }
      return context;
    }
    """
    cdef cppclass CefPythonContextHandler:
        cpp_bool initialized_

    CefRefPtr[CefRequestContext] CefPythonCreateRequestContext(
            CefRequestContextSettings& settings,
            CefRefPtr[CefRequestContextHandler] handler,
            CefRefPtr[CefPythonContextHandler]& out_handler,
            int timeout_ms)
