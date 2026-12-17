import ballerina/http;
import ballerina/workflow;

# What the client gets back right after starting a durable onboarding.
#
# + workflowId - identifier of the running workflow instance, used to fetch the result later
public type OnboardingStarted record {|
    string workflowId;
|};

service /api on new http:Listener(servicePort) {

    # Legacy synchronous path: runs all 9 steps in one request, fails fast, nothing is persisted.
    # Kept for compatibility; prefer the durable path below for new integrations.
    resource function post corporateCustomerOnboarding(OnboardingRequest req)
            returns OnboardingResponse|http:InternalServerError {
        OnboardingResponse|error result = handleOnboarding(req);
        if result is error {
            return {body: {message: result.message()}};
        }
        return result;
    }

    # Durable path: starts the onboarding workflow and returns immediately with its ID.
    # Progress is persisted after each step, so a crash resumes instead of restarting onboarding.
    resource function post corporateCustomerOnboarding/durable(OnboardingRequest req)
            returns OnboardingStarted|http:InternalServerError {
        string|error workflowId = workflow:run(onboardCorporateCustomerWorkflow, req);
        if workflowId is error {
            return {body: {message: workflowId.message()}};
        }
        return {workflowId};
    }

    # Fetches the result of a durable onboarding started above. Waits up to the given timeout;
    # if onboarding is still in progress (including waiting on a human EDD sign-off), reports that
    # instead of failing.
    #
    # + workflowId - the id returned by the durable start resource
    # + timeoutSeconds - how long to wait for completion before reporting "in progress"
    resource function get corporateCustomerOnboarding/durable/[string workflowId]/result(int timeoutSeconds = 30)
            returns OnboardingResponse|http:Accepted|http:InternalServerError {
        OnboardingResponse|workflow:WorkflowInProgressError|error result =
            workflow:waitForResult(workflowId, timeout = {seconds: <decimal>timeoutSeconds});
        if result is workflow:WorkflowInProgressError {
            return {body: {message: "onboarding is still in progress", workflowId}};
        }
        if result is error {
            return {body: {message: result.message()}};
        }
        return result;
    }
}
