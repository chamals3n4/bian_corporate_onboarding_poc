import corporate_onboarding_poc.plm;
import corporate_onboarding_poc.docservices;
import corporate_onboarding_poc.partyref;
import corporate_onboarding_poc.legalentity;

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