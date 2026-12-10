#include <chrono>
#include <cstdint>

#include "multimodalinput/oh_input_manager.h"
#include "node_api.h"

namespace {

void OnInjectionAuthorization(Input_InjectionStatus status)
{
    (void)status;
}

napi_value Int32(napi_env env, int32_t value)
{
    napi_value result = nullptr;
    napi_create_int32(env, value, &result);
    return result;
}

napi_value RequestInjectionAuthorization(napi_env env, napi_callback_info info)
{
    (void)info;
    return Int32(env, OH_Input_RequestInjection(OnInjectionAuthorization));
}

napi_value GetInjectionStatus(napi_env env, napi_callback_info info)
{
    (void)info;
    Input_InjectionStatus injectionStatus = UNAUTHORIZED;
    const Input_Result result = OH_Input_QueryAuthorizedStatus(&injectionStatus);
    napi_value value = nullptr;
    napi_create_object(env, &value);
    napi_set_named_property(env, value, "result", Int32(env, result));
    napi_set_named_property(env, value, "status", Int32(env, injectionStatus));
    return value;
}

int32_t InjectKey(int32_t keyCode, Input_KeyEventAction action)
{
    Input_KeyEvent* event = OH_Input_CreateKeyEvent();
    if (event == nullptr) {
        return INPUT_SERVICE_EXCEPTION;
    }

    const auto now = std::chrono::steady_clock::now().time_since_epoch();
    const int64_t actionTime = std::chrono::duration_cast<std::chrono::microseconds>(now).count();
    OH_Input_SetKeyEventKeyCode(event, keyCode);
    OH_Input_SetKeyEventAction(event, action);
    OH_Input_SetKeyEventActionTime(event, actionTime);
    const int32_t result = OH_Input_InjectKeyEvent(event);
    OH_Input_DestroyKeyEvent(&event);
    return result;
}

napi_value InjectCtrlV(napi_env env, napi_callback_info info)
{
    (void)info;
    const int32_t controlDown = InjectKey(KEYCODE_CTRL_LEFT, KEY_ACTION_DOWN);
    if (controlDown != INPUT_SUCCESS) {
        return Int32(env, controlDown);
    }

    const int32_t vDown = InjectKey(KEYCODE_V, KEY_ACTION_DOWN);
    const int32_t vUp = vDown == INPUT_SUCCESS ? InjectKey(KEYCODE_V, KEY_ACTION_UP) : vDown;
    const int32_t controlUp = InjectKey(KEYCODE_CTRL_LEFT, KEY_ACTION_UP);
    if (vDown != INPUT_SUCCESS) {
        return Int32(env, vDown);
    }
    if (vUp != INPUT_SUCCESS) {
        return Int32(env, vUp);
    }
    return Int32(env, controlUp);
}

napi_value Initialize(napi_env env, napi_value exports)
{
    const napi_property_descriptor properties[] = {
        { "requestInjectionAuthorization", nullptr, RequestInjectionAuthorization, nullptr, nullptr, nullptr,
          napi_default, nullptr },
        { "getInjectionStatus", nullptr, GetInjectionStatus, nullptr, nullptr, nullptr, napi_default, nullptr },
        { "injectCtrlV", nullptr, InjectCtrlV, nullptr, nullptr, nullptr, napi_default, nullptr }
    };
    napi_define_properties(env, exports, sizeof(properties) / sizeof(properties[0]), properties);
    return exports;
}

napi_module module = {
    1,
    0,
    nullptr,
    Initialize,
    "textinject",
    nullptr,
    { nullptr, nullptr, nullptr, nullptr }
};

} // namespace

extern "C" __attribute__((constructor)) void RegisterTextInjectModule()
{
    napi_module_register(&module);
}
