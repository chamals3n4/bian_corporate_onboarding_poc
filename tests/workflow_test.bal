import ballerina/test;
import corporate_onboarding_poc.plm;

// Replaces registerParty() during tests, so no HTTP call is made.
// Each test sets what it returns with test:when(...).thenReturn(...).
@test:Mock {functionName: "registerParty"}
test:MockFunction registerPartyMock = new ();

final OnboardingRequest & readonly sampleRequest = {
    corporateEntityName: "ABC Pvt Ltd",
    registrationNumber: "PV12345",
    entityType: "PrivateLimitedCompany",
    jurisdictionOfIncorporation: "LK",
    riskClassification: "Standard",
    documentReferences: ["DOC-001"]
};

@test:Config
function step1MapsRequestToBian() {
    plm:PartyRelationshipAdministrativePlan plan = mapToRegisterParty(sampleRequest);
    test:assertEquals(plan.PartyReference?.PartyName?.Name, "ABC Pvt Ltd");
    test:assertEquals(plan.PartyReference?.PartyType, "Organisation");
}

@test:Config
function step1SuccessReturnsPartyId() returns error? {
    plm:PartyRelationshipAdministrativePlan fakeReply = {CustomerReference: {PartyReference: "PTY-001"}};
    test:when(registerPartyMock).thenReturn(fakeReply);

    OnboardingResponse res = check handleOnboarding(sampleRequest);
    test:assertEquals(res.partyReference, "PTY-001");
}

@test:Config
function step1BackendFailureStopsWorkflow() {
    test:when(registerPartyMock).thenReturn(error("connection refused"));

    OnboardingResponse|error res = handleOnboarding(sampleRequest);
    test:assertTrue(res is error);
    if res is error {
        test:assertTrue(res.message().startsWith("Step 1"));
    }
}

@test:Config
function step1MissingIdIsAnError() {
    plm:PartyRelationshipAdministrativePlan emptyReply = {};
    test:when(registerPartyMock).thenReturn(emptyReply);

    test:assertTrue(handleOnboarding(sampleRequest) is error);
}