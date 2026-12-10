import ballerina/http;


service /api on new http:Listener(servicePort) {
    resource function post corporateCustomerOnboarding(OnboardingRequest req)
            returns OnboardingResponse|http:InternalServerError {
        OnboardingResponse|error result = handleOnboarding(req);
        if result is error {
            return {body: {message: result.message()}};
        }
        return result;
    }
}