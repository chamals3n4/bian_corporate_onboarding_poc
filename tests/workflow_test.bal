import ballerina/test;
import corporate_onboarding_poc.docservices;
import corporate_onboarding_poc.plm;

// ---------- Fakes for the BIAN calls ----------

@test:Mock {functionName: "registerParty"}
test:MockFunction registerPartyMock = new ();

@test:Mock {functionName: "retrieveQualification"}
test:MockFunction retrieveQualificationMock = new ();

@test:Mock {functionName: "verifyDocument"}
test:MockFunction verifyDocumentMock = new ();

// ---------- Sample data ----------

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

final plm:Qualification & readonly eligibleReply = {
    QualificationTaskResult: {AssessmentResult: "Eligible"}
};

final plm:Qualification & readonly notEligibleReply = {
    QualificationTaskResult: {AssessmentResult: "NotEligible"}
};

final docservices:DocumentServiceProcedure & readonly verifiedReply = {
    DocumentServiceProcedureDocumentServiceReference: {DocumentServiceOutcome: "Verified"}
};

final docservices:DocumentServiceProcedure & readonly rejectedReply = {
    DocumentServiceProcedureDocumentServiceReference: {DocumentServiceOutcome: "Expired"}
};

# Every BIAN call succeeds. Tests change only the call they are testing.
function stubHappyPath() {
    test:when(registerPartyMock).thenReturn(registeredReply);
    test:when(retrieveQualificationMock).thenReturn(eligibleReply);
    test:when(verifyDocumentMock).thenReturn(verifiedReply);
}

# Checks that the workflow failed at the given step.
function assertFailedAt(OnboardingResponse|error res, string stepPrefix) {
    test:assertTrue(res is error, "expected the workflow to fail");
    if res is error {
        test:assertTrue(res.message().startsWith(stepPrefix), "wrong step: " + res.message());
    }
}

// ---------- Happy path ----------

@test:Config
function allStepsSoFarSucceed() returns error? {
    stubHappyPath();
    OnboardingResponse res = check handleOnboarding(sampleRequest);
    test:assertEquals(res.partyReference, "PTY-001");
    test:assertEquals(res.status, "STEP_3_COMPLETED");
}

// ---------- Step 1 ----------

@test:Config
function step1MapsRequestToBian() {
    plm:PartyRelationshipAdministrativePlan plan = mapToRegisterParty(sampleRequest);
    test:assertEquals(plan.PartyReference?.PartyName?.Name, "ABC Pvt Ltd");
    test:assertEquals(plan.PartyReference?.PartyType, "Organisation");
}

@test:Config
function step1BackendFailureStopsWorkflow() {
    stubHappyPath();
    test:when(registerPartyMock).thenReturn(error("connection refused"));
    assertFailedAt(handleOnboarding(sampleRequest), "Step 1");
}

@test:Config
function step1MissingIdIsAnError() {
    stubHappyPath();
    plm:PartyRelationshipAdministrativePlan emptyReply = {};
    test:when(registerPartyMock).thenReturn(emptyReply);
    test:assertTrue(handleOnboarding(sampleRequest) is error);
}

// ---------- Step 2 ----------

@test:Config
function step2QualificationIdIsCheckType() {
    test:assertEquals(qualificationIdFor("EligibilityCheck"), "EligibilityCheck");
}

@test:Config
function step2NotEligibleStopsWorkflow() {
    stubHappyPath();
    test:when(retrieveQualificationMock).thenReturn(notEligibleReply);
    assertFailedAt(handleOnboarding(sampleRequest), "Step 2");
}

@test:Config
function step2MissingResultStopsWorkflow() {
    stubHappyPath();
    plm:Qualification emptyQualification = {};
    test:when(retrieveQualificationMock).thenReturn(emptyQualification);
    assertFailedAt(handleOnboarding(sampleRequest), "Step 2");
}

@test:Config
function step2BackendFailureStopsWorkflow() {
    stubHappyPath();
    test:when(retrieveQualificationMock).thenReturn(error("connection refused"));
    assertFailedAt(handleOnboarding(sampleRequest), "Step 2");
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
function step3RejectedDocumentStopsWorkflow() {
    stubHappyPath();
    test:when(verifyDocumentMock).thenReturn(rejectedReply);
    assertFailedAt(handleOnboarding(sampleRequest), "Step 3");
}

@test:Config
function step3BackendFailureStopsWorkflow() {
    stubHappyPath();
    test:when(verifyDocumentMock).thenReturn(error("connection refused"));
    assertFailedAt(handleOnboarding(sampleRequest), "Step 3");
}

@test:Config
function step3NoDocumentsIsAnError() {
    stubHappyPath();
    OnboardingRequest noDocs = {
        corporateEntityName: "ABC Pvt Ltd",
        registrationNumber: "PV12345",
        entityType: "PrivateLimitedCompany",
        jurisdictionOfIncorporation: "LK",
        riskClassification: "Standard",
        documentReferences: []
    };
    assertFailedAt(handleOnboarding(noDocs), "Step 3");
}