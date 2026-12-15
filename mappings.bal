import corporate_onboarding_poc.plm;
import corporate_onboarding_poc.docservices;
import corporate_onboarding_poc.partyref;
import corporate_onboarding_poc.legalentity;
import corporate_onboarding_poc.creditrating;
import corporate_onboarding_poc.legalcompliance;

# Step 1: build the PartyRelationshipAdministrativePlan for PLM Initiate.
#
# + req - the onboarding request from the client
# + return - the BIAN PartyRelationshipAdministrativePlan to send
function mapToRegisterParty(OnboardingRequest req) returns plm:PartyRelationshipAdministrativePlan => {
    PartyReference: {
        PartyName: {Name: req.corporateEntityName},
        PartyType: "Organisation",
        PartyLegalStructureType: req.entityType,
        PartyIdentification: {
            PartyIdentificationType: "Registrationauthorityidentification",
            PartyIdentification: {IdentifierValue: req.registrationNumber}
        }
    },
    PartyLife\-cycleMaintenanceTaskType: "InitialOnboarding"
};

# Step 1 result: the party ID used by later steps.
# Assumption (open question in CLAUDE.md): v14 has no ID field, so we use CustomerReference.PartyReference.
#
# + result - the PLM Initiate reply
# + return - the party ID, or an error if the reply has none
function extractPartyId(plm:PartyRelationshipAdministrativePlan result) returns string|error {
    string? id = result.CustomerReference?.PartyReference;
    if id is () || id == "" {
        return error("no CustomerReference.PartyReference in response");
    }
    return id;
}

# Step 3: build one document verification procedure for DocumentServices Initiate.
#
# + partyId - party reference from Step 1
# + documentRef - one submitted document reference
# + return - the BIAN DocumentServiceProcedure to send
function mapToVerifyDocument(string partyId, string documentRef) returns docservices:DocumentServiceProcedure => {
    DocumentServiceProcedureCustomerReference: {PartyReference: partyId},
    DocumentServiceProcedureDocumentReference: {
        DocumentIdentification: {IdentifierValue: documentRef}
    },
    DocumentServiceProcedureDocumentServiceReference: {
        DocumentServiceType: "DocumentVerification"
    }
};

# Step 3 result: did the document pass verification?
# Assumption (open question): BIAN v14 has no outcome list, so "Verified" means pass.
#
# + result - the DocumentServices reply
# + return - true only if the outcome is "Verified"
function isDocumentVerified(docservices:DocumentServiceProcedure result) returns boolean {
    string? outcome = result.DocumentServiceProcedureDocumentServiceReference?.DocumentServiceOutcome;
    return outcome is string && outcome.toLowerAscii() == "verified";
}

# Step 2 POC assumption: a qualification's ID is its BIAN check type (e.g. "EligibilityCheck").
# BIAN v14 does not say how qualification IDs are returned. See CLAUDE.md, POC assumptions.
#
# + checkType - the BIAN QualificationType (Assessmenttypevalues)
# + return - the qualification ID to use in the URL
function qualificationIdFor(plm:Assessmenttypevalues checkType) returns string => checkType;

# Step 2 result: is the onboarding request eligible to continue?
# POC assumption: AssessmentResult must be "Eligible" (BIAN v14 gives no fixed list).
#
# + qualification - the RetrieveQualification reply
# + return - true only if the result is "Eligible"
function isOnboardingRequestEligible(plm:Qualification qualification) returns boolean {
    string? result = qualification.QualificationTaskResult?.AssessmentResult;
    return result is string && result.toLowerAscii() == "eligible";
}

# Step 4 POC assumption: which BIAN link types count as related parties.
# Each type is also used as the associations ID (same rule as Step 2).
final partyref:Party_Partyrelationshiptypevalues[] & readonly relatedPartyTypes = [
    "PartyIsParentOfParty",
    "PartyActsOnBehalfOfParty"
];

# Step 4 result: turn one BIAN association into a related party, if there is one.
#
# + association - the RetrieveAssociations reply
# + relationship - the link type that was asked for
# + return - the related party, or () if the reply names no party
function toRelatedParty(partyref:Associations association, string relationship) returns RelatedParty? {
    string? ref = association.AssociateReference?.PartyReference;
    if ref is () || ref == "" {
        return ();
    }
    return {partyReference: ref, relationship};
}

# Step 5 POC assumption: the legal entity directory ID is the party ID from Step 1.
#
# + partyId - party reference from Step 1
# + return - the legal entity directory ID
function legalEntityIdFor(string partyId) returns string => partyId;

# Step 5 check: does the bank's legal entity record match the registration number the customer gave?
#
# + entry - the Legal Entity Directory reply
# + registrationNumber - the registration number from the onboarding request
# + return - true only if the record has the same registration number
function matchesRegistration(legalentity:LegalEntityDirectoryEntry entry, string registrationNumber) returns boolean {
    string? registered = entry.LegalEntityReference?.OrganisationIdentification?.OrganisationIdentification?.IdentifierValue;
    return registered is string && registered == registrationNumber;
}
# Steps 6 and 7 POC assumption: a PLM Update task passes only if its
# PartyLife-cycleMaintenanceTaskResult is "Clear" (case-insensitive).
# BIAN v14 gives no fixed list of task results. See CLAUDE.md, POC assumptions.
#
# + result - the PLM Update reply
# + return - true only if the task result is "Clear"
function isTaskClear(plm:PartyRelationshipAdministrativePlan result) returns boolean {
    string? taskResult = result.PartyLife\-cycleMaintenanceTaskResult;
    return taskResult is string && taskResult.toLowerAscii() == "clear";
}

# Step 6: build one related party check for PLM Update.
# POC assumption: TaskType is "RelatedPartyCheck" and Task is "<relationship>:<relatedPartyReference>".
# PartyRelationshipType is set only when the relationship is a valid v14 PLM value.
#
# + related - one related party found in Step 4
# + return - the BIAN PartyRelationshipAdministrativePlan to send
function mapToRelatedPartyCheck(RelatedParty related) returns plm:PartyRelationshipAdministrativePlan {
    plm:PartyRelationshipAdministrativePlan plan = {
        PartyLife\-cycleMaintenanceTaskType: "RelatedPartyCheck",
        PartyLife\-cycleMaintenanceTask: {Task: string `${related.relationship}:${related.partyReference}`}
    };
    plm:Party_Partyrelationshiptypevalues|error relType = related.relationship.ensureType();
    if relType is plm:Party_Partyrelationshiptypevalues {
        plan.PartyRelationshipType = relType;
    }
    return plan;
}

# Step 7 POC assumption: Customer Due Diligence (CDD) runs KYC, PEP and AML assessments.
final plm:Assessmenttypevalues[] & readonly cddAssessments = ["KYCAssessment", "PEPAssessment", "AMLAssessment"];

# Step 7 POC assumption: Enhanced Due Diligence (EDD) adds a RiskAssessment to CDD.
final plm:Assessmenttypevalues[] & readonly eddAssessments = [...cddAssessments, "RiskAssessment"];

# Step 7 POC assumption: risk classes "Enhanced" and "High" need EDD; all others need CDD.
#
# + riskClassification - the risk class from the onboarding request
# + return - "EDD" for Enhanced or High, otherwise "CDD"
function dueDiligenceLevelFor(string riskClassification) returns DueDiligenceLevel =>
    riskClassification == "Enhanced" || riskClassification == "High" ? "EDD" : "CDD";

# Step 7: which assessments to run for a risk class.
#
# + riskClassification - the risk class from the onboarding request
# + return - the CDD list, or the EDD list for Enhanced or High
function dueDiligenceAssessmentsFor(string riskClassification) returns readonly & plm:Assessmenttypevalues[] =>
    dueDiligenceLevelFor(riskClassification) == "EDD" ? eddAssessments : cddAssessments;

# Step 7: build one due diligence assessment for PLM Update.
#
# + assessment - the BIAN assessment type, e.g. KYCAssessment
# + return - the BIAN PartyRelationshipAdministrativePlan to send
function mapToDueDiligenceAssessment(plm:Assessmenttypevalues assessment)
        returns plm:PartyRelationshipAdministrativePlan => {
    PartyLife\-cycleMaintenanceTaskType: assessment
};

# Step 8: build the credit rating request for Customer Credit Rating Initiate.
#
# + partyId - party reference from Step 1
# + return - the BIAN CustomerCreditRatingState to send
function mapToCreditRatingRequest(string partyId) returns creditrating:CustomerCreditRatingState => {
    CustomerReference: {PartyReference: partyId},
    CreditRatingAssessmentType: "Rating"
};

# Step 8 result: the customer's credit rating.
#
# + result - the Customer Credit Rating reply
# + return - the rating (e.g. "BBB"), or an error if the reply has none
function extractCreditRating(creditrating:CustomerCreditRatingState result) returns string|error {
    string? rating = result.CustomerCreditRatingRecord?.CustomerRatingValue;
    if rating is () || rating == "" {
        return error("no CustomerCreditRatingRecord.CustomerRatingValue in response");
    }
    return rating;
}

# Step 8 POC assumption: the credit rating scale, best to worst.
# BIAN v14 does not define rating values. See CLAUDE.md, POC assumptions.
final string[] & readonly creditRatingScale = ["AAA", "AA", "A", "BBB", "BB", "B", "CCC", "CC", "C", "D"];

# Step 8 policy check: the position of a minimum credit rating on the scale (0 is best).
# Also used at startup to reject a bad minimumCreditRating in Config.toml.
#
# + minimum - the lowest rating the bank accepts
# + return - its position on the scale, or an error naming the valid ratings
function creditRatingRankOf(string minimum) returns int|error {
    int? rank = creditRatingScale.indexOf(minimum);
    if rank is () {
        return error(string `minimum credit rating "${minimum}" is not on the rating scale ${creditRatingScale.toString()}`);
    }
    return rank;
}

# Step 8 check: is the rating on the scale and at or above the minimum?
#
# + rating - the customer's credit rating
# + minimum - the lowest rating the bank accepts
# + return - true only if the rating is on the scale and not worse than the minimum,
# or an error if the minimum is not on the scale
function meetsMinimumCreditRating(string rating, string minimum) returns boolean|error {
    int minimumRank = check creditRatingRankOf(minimum);
    int? ratingRank = creditRatingScale.indexOf(rating);
    return ratingRank is int && ratingRank <= minimumRank;
}

# Step 9: build the legal compliance check for Legal Compliance Evaluate.
#
# + partyId - party reference from Step 1
# + jurisdiction - jurisdiction of incorporation from the onboarding request
# + return - the BIAN LegalComplianceAssessment to send
function mapToLegalComplianceCheck(string partyId, string jurisdiction)
        returns legalcompliance:LegalComplianceAssessment => {
    LegalAssessmentType: "ComplianceCheck",
    CustomerReference: {PartyReference: partyId},
    JurisdictionReference: {Jurisdiction: jurisdiction}
};

# Step 9 result: is the customer legally compliant?
# POC assumption: AssessmentResult must be "Compliant" (BIAN v14 gives no fixed list).
#
# + result - the Legal Compliance reply
# + return - true only if the result is "Compliant"
function isLegallyCompliant(legalcompliance:LegalComplianceAssessment result) returns boolean {
    string? outcome = result.LegalAssessmentResult?.AssessmentResult;
    return outcome is string && outcome.toLowerAscii() == "compliant";
}
