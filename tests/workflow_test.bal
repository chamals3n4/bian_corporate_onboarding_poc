import corporate_onboarding_poc.creditrating;
import corporate_onboarding_poc.docservices;
import corporate_onboarding_poc.legalcompliance;
import corporate_onboarding_poc.legalentity;
import corporate_onboarding_poc.partyref;
import corporate_onboarding_poc.plm;

import ballerina/test;

// ---------- Fakes for the BIAN calls ----------

@test:Mock {functionName: "registerParty"}
test:MockFunction registerPartyMock = new ();

@test:Mock {functionName: "retrieveQualification"}
test:MockFunction retrieveQualificationMock = new ();

@test:Mock {functionName: "verifyDocument"}
test:MockFunction verifyDocumentMock = new ();

@test:Mock {functionName: "retrieveAssociation"}
test:MockFunction retrieveAssociationMock = new ();

@test:Mock {functionName: "retrieveLegalEntity"}
test:MockFunction retrieveLegalEntityMock = new ();

@test:Mock {functionName: "updatePartyLifecycle"}
test:MockFunction updatePartyLifecycleMock = new ();

@test:Mock {functionName: "initiateCreditRating"}
test:MockFunction initiateCreditRatingMock = new ();

@test:Mock {functionName: "evaluateLegalCompliance"}
test:MockFunction evaluateLegalComplianceMock = new ();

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

final partyref:Associations & readonly parentCompanyReply = {
    AssociateReference: {PartyReference: "PTY-900"},
    AssociateType: "PartyIsParentOfParty"
};

final partyref:Associations & readonly noAssociateReply = {};

final legalentity:LegalEntityDirectoryEntry & readonly matchingLegalEntityReply = {
    LegalEntityReference: {
        OrganisationIdentification: {
            OrganisationIdentificationType: "Certificateofincorporationnumber",
            OrganisationIdentification: {IdentifierValue: "PV12345"}
        },
        OrganisationLegalStructure: "Corporation"
    }
};

final legalentity:LegalEntityDirectoryEntry & readonly otherLegalEntityReply = {
    LegalEntityReference: {
        OrganisationIdentification: {
            OrganisationIdentificationType: "Certificateofincorporationnumber",
            OrganisationIdentification: {IdentifierValue: "PV99999"}
        }
    }
};

final plm:PartyRelationshipAdministrativePlan & readonly clearReply = {
    PartyLife\-cycleMaintenanceTaskResult: "Clear"
};

final plm:PartyRelationshipAdministrativePlan & readonly notClearReply = {
    PartyLife\-cycleMaintenanceTaskResult: "Referred"
};

final RelatedParty & readonly parentCompany = {partyReference: "PTY-900", relationship: "PartyIsParentOfParty"};

# A credit rating reply with the given rating.
#
# + rating - the rating to return, e.g. "BBB"
# + return - the Customer Credit Rating reply
function ratingReply(string rating) returns creditrating:CustomerCreditRatingState => {
    CustomerCreditRatingRecord: {CustomerRatingValue: rating}
};

# A legal compliance reply with the given result.
#
# + result - the assessment result to return, e.g. "Compliant"
# + return - the Legal Compliance reply
function complianceReply(string result) returns legalcompliance:LegalComplianceAssessment => {
    LegalAssessmentResult: {AssessmentResult: result}
};

# A sample request with the given risk class.
#
# + riskClassification - the risk class to use
# + return - the sample request with that risk class
function requestWithRisk(string riskClassification) returns OnboardingRequest => {
    corporateEntityName: sampleRequest.corporateEntityName,
    registrationNumber: sampleRequest.registrationNumber,
    entityType: sampleRequest.entityType,
    jurisdictionOfIncorporation: sampleRequest.jurisdictionOfIncorporation,
    riskClassification,
    documentReferences: sampleRequest.documentReferences
};

# Every BIAN call succeeds. Tests change only the call they are testing.
function stubHappyPath() {
    test:when(registerPartyMock).thenReturn(registeredReply);
    test:when(retrieveQualificationMock).thenReturn(eligibleReply);
    test:when(verifyDocumentMock).thenReturn(verifiedReply);
    test:when(retrieveAssociationMock).withArguments("PTY-001", "PartyIsParentOfParty").thenReturn(parentCompanyReply);
    test:when(retrieveAssociationMock).withArguments("PTY-001", "PartyActsOnBehalfOfParty").thenReturn(noAssociateReply);
    test:when(retrieveLegalEntityMock).thenReturn(matchingLegalEntityReply);
    test:when(updatePartyLifecycleMock).thenReturn(clearReply);
    // Argument-specific stubs outlive a test, so reset every one a test may override.
    test:when(updatePartyLifecycleMock).withArguments("PTY-001", mapToRelatedPartyCheck(parentCompany))
        .thenReturn(clearReply);
    foreach plm:Assessmenttypevalues assessment in eddAssessments {
        test:when(updatePartyLifecycleMock).withArguments("PTY-001", mapToDueDiligenceAssessment(assessment))
            .thenReturn(clearReply);
    }
    test:when(initiateCreditRatingMock).thenReturn(ratingReply("BBB"));
    test:when(evaluateLegalComplianceMock).thenReturn(complianceReply("Compliant"));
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
    test:assertEquals(res.status, "COMPLETED");
    test:assertEquals(res.relatedParties, [{partyReference: "PTY-900", relationship: "PartyIsParentOfParty"}]);
    test:assertEquals(res.dueDiligenceLevel, "CDD");
    test:assertEquals(res.creditRating, "BBB");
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

// ---------- Step 4 ----------

@test:Config
function step4MapsAssociationToRelatedParty() {
    test:assertEquals(toRelatedParty(parentCompanyReply, "PartyIsParentOfParty"),
            {partyReference: "PTY-900", relationship: "PartyIsParentOfParty"});
    test:assertEquals(toRelatedParty(noAssociateReply, "PartyActsOnBehalfOfParty"), ());
}

@test:Config
function step4NoRelatedPartiesIsFine() returns error? {
    stubHappyPath();
    test:when(retrieveAssociationMock).withArguments("PTY-001", "PartyIsParentOfParty").thenReturn(noAssociateReply);
    OnboardingResponse res = check handleOnboarding(sampleRequest);
    test:assertEquals(res.relatedParties.length(), 0);
}

@test:Config
function step4BackendFailureStopsWorkflow() {
    stubHappyPath();
    test:when(retrieveAssociationMock).withArguments("PTY-001", "PartyIsParentOfParty")
        .thenReturn(error("connection refused"));
    assertFailedAt(handleOnboarding(sampleRequest), "Step 4");
}

// ---------- Step 5 ----------

@test:Config
function step5MatchesRegistrationNumber() {
    test:assertTrue(matchesRegistration(matchingLegalEntityReply, "PV12345"));
    test:assertFalse(matchesRegistration(otherLegalEntityReply, "PV12345"));
}

@test:Config
function step5MismatchStopsWorkflow() {
    stubHappyPath();
    test:when(retrieveLegalEntityMock).thenReturn(otherLegalEntityReply);
    assertFailedAt(handleOnboarding(sampleRequest), "Step 5");
}

@test:Config
function step5MissingRecordStopsWorkflow() {
    stubHappyPath();
    legalentity:LegalEntityDirectoryEntry emptyEntry = {};
    test:when(retrieveLegalEntityMock).thenReturn(emptyEntry);
    assertFailedAt(handleOnboarding(sampleRequest), "Step 5");
}

@test:Config
function step5BackendFailureStopsWorkflow() {
    stubHappyPath();
    test:when(retrieveLegalEntityMock).thenReturn(error("connection refused"));
    assertFailedAt(handleOnboarding(sampleRequest), "Step 5");
}

// ---------- Step 6 ----------

@test:Config
function step6MapsRelatedPartyCheck() {
    plm:PartyRelationshipAdministrativePlan plan = mapToRelatedPartyCheck(parentCompany);
    test:assertEquals(plan.PartyLife\-cycleMaintenanceTaskType, "RelatedPartyCheck");
    test:assertEquals(plan.PartyLife\-cycleMaintenanceTask?.Task, "PartyIsParentOfParty:PTY-900");
    test:assertEquals(plan.PartyRelationshipType, "PartyIsParentOfParty");
}

@test:Config
function step6UnknownRelationshipIsLeftOut() {
    plm:PartyRelationshipAdministrativePlan plan = mapToRelatedPartyCheck({partyReference: "PTY-901", relationship: "Unknown"});
    test:assertEquals(plan.PartyLife\-cycleMaintenanceTask?.Task, "Unknown:PTY-901");
    test:assertEquals(plan.PartyRelationshipType, ());
}

@test:Config
function step6RelatedPartyNotClearStopsWorkflow() {
    stubHappyPath();
    test:when(updatePartyLifecycleMock).withArguments("PTY-001", mapToRelatedPartyCheck(parentCompany))
        .thenReturn(notClearReply);
    OnboardingResponse|error res = handleOnboarding(sampleRequest);
    assertFailedAt(res, "Step 6 (Related Parties) failed");
    if res is error {
        test:assertTrue(res.message().includes("PTY-900"), "error should name the related party");
    }
}

@test:Config
function step6NoRelatedPartiesPasses() returns error? {
    stubHappyPath();
    test:when(retrieveAssociationMock).withArguments("PTY-001", "PartyIsParentOfParty").thenReturn(noAssociateReply);
    // Any Step 6 call would fail, so passing proves no related party check was sent.
    test:when(updatePartyLifecycleMock).withArguments("PTY-001", mapToRelatedPartyCheck(parentCompany))
        .thenReturn(notClearReply);
    OnboardingResponse res = check handleOnboarding(sampleRequest);
    test:assertEquals(res.status, "COMPLETED");
}

@test:Config
function step6BackendFailureStopsWorkflow() {
    stubHappyPath();
    test:when(updatePartyLifecycleMock).withArguments("PTY-001", mapToRelatedPartyCheck(parentCompany))
        .thenReturn(error("connection refused"));
    assertFailedAt(handleOnboarding(sampleRequest), "Step 6 (Related Parties) failed");
}

// ---------- Step 7 ----------

@test:Config
function step7MapsAssessment() {
    plm:PartyRelationshipAdministrativePlan plan = mapToDueDiligenceAssessment("KYCAssessment");
    test:assertEquals(plan.PartyLife\-cycleMaintenanceTaskType, "KYCAssessment");
}

@test:Config
function step7StandardRiskRunsCdd() returns error? {
    test:assertEquals(dueDiligenceAssessmentsFor("Standard"), ["KYCAssessment", "PEPAssessment", "AMLAssessment"]);
    stubHappyPath();
    // RiskAssessment is EDD only, so a failing one must not be called for Standard risk.
    test:when(updatePartyLifecycleMock).withArguments("PTY-001", mapToDueDiligenceAssessment("RiskAssessment"))
        .thenReturn(notClearReply);
    OnboardingResponse res = check handleOnboarding(sampleRequest);
    test:assertEquals(res.status, "COMPLETED");
    test:assertEquals(res.dueDiligenceLevel, "CDD");
}

@test:Config
function step7HighRiskRunsEdd() returns error? {
    test:assertEquals(dueDiligenceAssessmentsFor("High"),
            ["KYCAssessment", "PEPAssessment", "AMLAssessment", "RiskAssessment"]);
    test:assertEquals(dueDiligenceAssessmentsFor("Enhanced").length(), 4);
    stubHappyPath();
    OnboardingResponse res = check handleOnboarding(requestWithRisk("High"));
    test:assertEquals(res.status, "COMPLETED");
    test:assertEquals(res.dueDiligenceLevel, "EDD");
}

@test:Config
function step7HighRiskFailingRiskAssessmentStopsWorkflow() {
    stubHappyPath();
    test:when(updatePartyLifecycleMock).withArguments("PTY-001", mapToDueDiligenceAssessment("RiskAssessment"))
        .thenReturn(notClearReply);
    assertFailedAt(handleOnboarding(requestWithRisk("High")), "Step 7 (Due Diligence) failed: RiskAssessment");
}

@test:Config {dataProvider: cddAssessmentCases}
function step7AssessmentNotClearStopsWorkflow(plm:Assessmenttypevalues assessment) {
    stubHappyPath();
    test:when(updatePartyLifecycleMock).withArguments("PTY-001", mapToDueDiligenceAssessment(assessment))
        .thenReturn(notClearReply);
    assertFailedAt(handleOnboarding(sampleRequest), "Step 7 (Due Diligence) failed: " + assessment);
}

function cddAssessmentCases() returns map<[plm:Assessmenttypevalues]> => {
    kyc: ["KYCAssessment"],
    pep: ["PEPAssessment"],
    aml: ["AMLAssessment"]
};

@test:Config
function step7BackendFailureStopsWorkflow() {
    stubHappyPath();
    test:when(updatePartyLifecycleMock).withArguments("PTY-001", mapToDueDiligenceAssessment("KYCAssessment"))
        .thenReturn(error("connection refused"));
    assertFailedAt(handleOnboarding(sampleRequest), "Step 7 (Due Diligence) failed for KYCAssessment");
}

// ---------- Step 8 ----------

@test:Config
function step8MapsCreditRatingRequest() {
    creditrating:CustomerCreditRatingState request = mapToCreditRatingRequest("PTY-001");
    test:assertEquals(request.CustomerReference?.PartyReference, "PTY-001");
    test:assertEquals(request.CreditRatingAssessmentType, "Rating");
}

@test:Config
function step8MeetsMinimumCreditRating() returns error? {
    test:assertTrue(check meetsMinimumCreditRating("AAA", "BB"));
    test:assertTrue(check meetsMinimumCreditRating("BB", "BB"));
    test:assertFalse(check meetsMinimumCreditRating("B", "BB"));
    test:assertFalse(check meetsMinimumCreditRating("XYZ", "BB"));
    test:assertTrue(meetsMinimumCreditRating("BB", "Z") is error, "a minimum off the scale must be an error");
}

@test:Config
function step8StartupCheckRejectsBadMinimum() returns error? {
    test:assertEquals(check creditRatingRankOf("AAA"), 0);
    test:assertEquals(check creditRatingRankOf("BB"), 4);
    test:assertTrue(creditRatingRankOf("Z") is error, "a minimum off the scale must be rejected");
}

@test:Config
function step8RatingAtMinimumPasses() returns error? {
    stubHappyPath();
    test:when(initiateCreditRatingMock).thenReturn(ratingReply("BB"));
    OnboardingResponse res = check handleOnboarding(sampleRequest);
    test:assertEquals(res.status, "COMPLETED");
    test:assertEquals(res.creditRating, "BB");
}

@test:Config
function step8RatingBelowMinimumStopsWorkflow() {
    stubHappyPath();
    test:when(initiateCreditRatingMock).thenReturn(ratingReply("CCC"));
    OnboardingResponse|error res = handleOnboarding(sampleRequest);
    assertFailedAt(res, "Step 8 (Credit Process) failed");
    if res is error {
        test:assertTrue(res.message().includes("CCC") && res.message().includes("BB"),
                "error should name the rating and the minimum: " + res.message());
    }
}

@test:Config
function step8MissingRatingStopsWorkflow() {
    stubHappyPath();
    creditrating:CustomerCreditRatingState emptyReply = {};
    test:when(initiateCreditRatingMock).thenReturn(emptyReply);
    assertFailedAt(handleOnboarding(sampleRequest), "Step 8 (Credit Process) failed");
}

@test:Config
function step8UnknownRatingStopsWorkflow() {
    stubHappyPath();
    test:when(initiateCreditRatingMock).thenReturn(ratingReply("XYZ"));
    assertFailedAt(handleOnboarding(sampleRequest), "Step 8 (Credit Process) failed");
}

@test:Config
function step8BackendFailureStopsWorkflow() {
    stubHappyPath();
    test:when(initiateCreditRatingMock).thenReturn(error("connection refused"));
    assertFailedAt(handleOnboarding(sampleRequest), "Step 8 (Credit Process) failed");
}

// ---------- Step 9 ----------

@test:Config
function step9MapsLegalComplianceCheck() {
    legalcompliance:LegalComplianceAssessment assessment = mapToLegalComplianceCheck("PTY-001", "LK");
    test:assertEquals(assessment.LegalAssessmentType, "ComplianceCheck");
    test:assertEquals(assessment.CustomerReference?.PartyReference, "PTY-001");
    test:assertEquals(assessment.JurisdictionReference?.Jurisdiction, "LK");
}

@test:Config
function step9CompliantPasses() returns error? {
    stubHappyPath();
    test:when(evaluateLegalComplianceMock).thenReturn(complianceReply("compliant"));
    OnboardingResponse res = check handleOnboarding(sampleRequest);
    test:assertEquals(res.status, "COMPLETED");
}

@test:Config
function step9NotCompliantStopsWorkflow() {
    stubHappyPath();
    test:when(evaluateLegalComplianceMock).thenReturn(complianceReply("NonCompliant"));
    assertFailedAt(handleOnboarding(sampleRequest), "Step 9 (Legal Process) failed");
}

@test:Config
function step9MissingResultStopsWorkflow() {
    stubHappyPath();
    legalcompliance:LegalComplianceAssessment emptyReply = {};
    test:when(evaluateLegalComplianceMock).thenReturn(emptyReply);
    assertFailedAt(handleOnboarding(sampleRequest), "Step 9 (Legal Process) failed");
}

@test:Config
function step9BackendFailureStopsWorkflow() {
    stubHappyPath();
    test:when(evaluateLegalComplianceMock).thenReturn(error("connection refused"));
    assertFailedAt(handleOnboarding(sampleRequest), "Step 9 (Legal Process) failed");
}
