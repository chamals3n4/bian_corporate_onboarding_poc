import ballerina/test;
import corporate_onboarding_poc.docservices;
import corporate_onboarding_poc.plm;

// Fakes for the BIAN calls — each test decides what they return
@test:Mock {functionName: "registerParty"}
test:MockFunction registerPartyMock = new ();

@test:Mock {functionName: "verifyDocument"}
test:MockFunction verifyDocumentMock = new ();

final OnboardingRequest & readonly sampleRequest = {
    corporateEntityName: "ABC Pvt Ltd",
    registrationNumber: "PV12345",
    entityType: "PrivateLimitedCompany",
    jurisdictionOfIncorporation: "LK",
    riskClassification: "Standard",
    documentReferences: ["DOC-001", "DOC-002"]
};

final plm:PartyRelationshipAdministrativePlan & readonly registeredReply = {
    CustomerReference: {PartyReference: "PTY-001"}
};

final docservices:DocumentServiceProcedure & readonly verifiedReply = {
    DocumentServiceProcedureDocumentServiceReference: {DocumentServiceOutcome: "Verified"}
};

final docservices:DocumentServiceProcedure & readonly rejectedReply = {
    DocumentServiceProcedureDocumentServiceReference: {DocumentServiceOutcome: "Expired"}
};

// ---------- Step 1 ----------

@test:Config
function step1MapsRequestToBian() {
    plm:PartyRelationshipAdministrativePlan plan = mapToRegisterParty(sampleRequest);
    test:assertEquals(plan.PartyReference?.PartyName?.Name, "ABC Pvt Ltd");
    test:assertEquals(plan.PartyReference?.PartyType, "Organisation");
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

// ---------- Step 3 ----------

@test:Config
function step3MapsDocumentToBian() {
    docservices:DocumentServiceProcedure proc = mapToVerifyDocument("PTY-001", "DOC-001");
    test:assertEquals(proc.DocumentServiceProcedureCustomerReference?.PartyReference, "PTY-001");
    test:assertEquals(proc.DocumentServiceProcedureDocumentReference?.DocumentIdentification?.IdentifierValue, "DOC-001");
    test:assertEquals(proc.DocumentServiceProcedureDocumentServiceReference?.DocumentServiceType, "DocumentVerification");
}

@test:Config
function step3AllDocumentsVerifiedCompletes() returns error? {
    test:when(registerPartyMock).thenReturn(registeredReply);
    test:when(verifyDocumentMock).thenReturn(verifiedReply);

    OnboardingResponse res = check handleOnboarding(sampleRequest);
    test:assertEquals(res.partyReference, "PTY-001");
    test:assertEquals(res.status, "STEP_3_COMPLETED");
}

@test:Config
function step3RejectedDocumentStopsWorkflow() {
    test:when(registerPartyMock).thenReturn(registeredReply);
    test:when(verifyDocumentMock).thenReturn(rejectedReply);

    OnboardingResponse|error res = handleOnboarding(sampleRequest);
    test:assertTrue(res is error);
    if res is error {
        test:assertTrue(res.message().includes("not verified"));
    }
}

@test:Config
function step3BackendFailureStopsWorkflow() {
    test:when(registerPartyMock).thenReturn(registeredReply);
    test:when(verifyDocumentMock).thenReturn(error("connection refused"));

    OnboardingResponse|error res = handleOnboarding(sampleRequest);
    test:assertTrue(res is error);
    if res is error {
        test:assertTrue(res.message().startsWith("Step 3"));
    }
}

@test:Config
function step3NoDocumentsIsAnError() returns error? {
    test:when(registerPartyMock).thenReturn(registeredReply);
    OnboardingRequest noDocs = check sampleRequest.cloneWithType();
    noDocs.documentReferences = [];
    test:assertTrue(handleOnboarding(noDocs) is error);
}