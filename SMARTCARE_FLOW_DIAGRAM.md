# Smart Care Plan - System Flow Diagram

## 📊 Complete Appointment Booking Flow with Smart Care Plan

```mermaid
flowchart TD
    Start([Patient Books Appointment]) --> A[Select Hospital & Doctor]
    A --> B[Choose Date & Time Slot]
    B --> C[Fill Appointment Details]
    C --> D[Tap Confirm Button]
    
    D --> E{Check SmartCare Plan}
    
    E --> F[Query Firestore:<br/>smartcareplans collection]
    F --> G{Validate Plan}
    
    G -->|PatientID Match ✅<br/>Status = Active ✅<br/>ExpiresAt > Now ✅| H[Plan ACTIVE]
    G -->|No Match ❌<br/>OR<br/>Expired ❌| I[Plan INACTIVE]
    
    H --> J[Set isPaid = true]
    J --> K[Set paymentMethod =<br/>'SmartCare Plan']
    K --> L[Set amountPaid = 0]
    L --> M[Save Appointment Directly]
    
    I --> N[Fetch Consultation Fee]
    N --> O[Open Razorpay Gateway]
    O --> P{Payment Success?}
    P -->|Yes ✅| Q[Set payment details]
    P -->|No ❌| R[Show Error & Retry]
    R --> O
    Q --> S[Save Appointment]
    
    M --> T[Show Success Dialog]
    S --> T
    T --> U[Navigate to<br/>My Appointments]
    
    style H fill:#dcfce7,stroke:#166534,stroke-width:2px
    style I fill:#fee2e2,stroke:#991b1b,stroke-width:2px
    style J fill:#dcfce7,stroke:#166534,stroke-width:2px
    style K fill:#dcfce7,stroke:#166534,stroke-width:2px
    style L fill:#dcfce7,stroke:#166534,stroke-width:2px
    style N fill:#dbeafe,stroke:#1e40af,stroke-width:2px
    style O fill:#dbeafe,stroke:#1e40af,stroke-width:2px
```

---

## 🔍 SmartCare Plan Validation Logic

```mermaid
flowchart LR
    subgraph Firestore Query
        A[smartcareplans<br/>collection] --> B{Filter Conditions}
        
        B --> C[patientId ==<br/>currentPatient]
        B --> D[status ==<br/>'active']
        B --> E[expiresAt ><br/>Timestamp.now]
        
        C --> F{All<br/>Conditions<br/>Met?}
        D --> F
        E --> F
        
        F -->|YES ✅| G[Return Plan Document<br/>_hasActiveSmartPlan = true]
        F -->|NO ❌| H[No Results<br/>_hasActiveSmartPlan = false]
    end
    
    style G fill:#dcfce7,stroke:#166534,stroke-width:2px
    style H fill:#fee2e2,stroke:#991b1b,stroke-width:2px
```

---

## 💰 Payment Decision Tree

```mermaid
flowchart TD
    A[Appointment Booking] --> B{Has Active<br/>SmartCare Plan?}
    
    B -->|YES ✅| C[FREE CONSULTATION]
    C --> D[isPaid = true]
    D --> E[paymentMethod = 'SmartCare Plan']
    E --> F[amountPaid = 0]
    F --> G[Skip Razorpay]
    G --> H[Save to Firestore]
    
    B -->|NO ❌| I[PAID CONSULTATION]
    I --> J[Fetch consultation fee ₹X]
    J --> K[Open Razorpay]
    K --> L{Payment<br/>Successful?}
    
    L -->|YES ✅| M[isPaid = true]
    M --> N[paymentMethod = 'Razorpay']
    N --> O[amountPaid = X]
    O --> P[Save to Firestore]
    
    L -->|NO ❌| Q[Show Error]
    Q --> K
    
    style C fill:#dcfce7,stroke:#166534,stroke-width:2px
    style D fill:#dcfce7,stroke:#166534,stroke-width:2px
    style E fill:#dcfce7,stroke:#166534,stroke-width:2px
    style F fill:#dcfce7,stroke:#166534,stroke-width:2px
    style I fill:#fee2e2,stroke:#991b1b,stroke-width:2px
    style M fill:#dbeafe,stroke:#1e40af,stroke-width:2px
    style N fill:#dbeafe,stroke:#1e40af,stroke-width:2px
    style O fill:#dbeafe,stroke:#1e40af,stroke-width:2px
```

---

## 🎨 UI Component Flow

```mermaid
flowchart TB
    subgraph "Book Appointment Page"
        A[Page Load] --> B[_checkSmartPlanStatus]
        B --> C{Update State<br/>_hasActiveSmartPlan}
        
        C --> D[Build UI]
        
        D --> E{Show Smart Plan Badge?}
        E -->|YES ✅| F[Green Gradient Badge<br/>🎉 SmartCare Plan Active!]
        E -->|NO ❌| G[No Badge]
        
        D --> H{Build Fee Card}
        H --> I{Has Smart Plan?}
        I -->|YES ✅| J[Green Card<br/>Consultation Fee: FREE<br/>Your plan covers this]
        I -->|NO ❌| K[Blue Card<br/>Consultation Fee: ₹X<br/>Payable via Razorpay]
        
        D --> L[Submit Button]
        L --> M{On Tap}
        M --> N{Has Smart Plan?}
        N -->|YES ✅| O[Save Direct<br/>No Payment]
        N -->|NO ❌| P[Open Razorpay<br/>Then Save]
    end
    
    style F fill:#dcfce7,stroke:#166534,stroke-width:2px
    style J fill:#dcfce7,stroke:#166534,stroke-width:2px
    style K fill:#dbeafe,stroke:#1e40af,stroke-width:2px
    style O fill:#dcfce7,stroke:#166534,stroke-width:2px
    style P fill:#dbeafe,stroke:#1e40af,stroke-width:2px
```

---

## 🗄️ Firestore Data Flow

```mermaid
flowchart LR
    subgraph "Collections"
        A[smartcareplans]
        B[appointments]
        C[doctors]
        D[patients]
    end
    
    A -->|Query: Check Status| E{Validation}
    D -->|Filter by patientId| E
    
    E -->|Active ✅| F[Set Free Consultation]
    E -->|Inactive ❌| G[Require Payment]
    
    C -->|Get doctorId| H[Fetch Fee]
    H --> G
    
    F --> I[appointmentData]
    G --> J[appointmentData +<br/>payment details]
    
    I --> B[Save to Firestore]
    J --> B
    
    style A fill:#fef3c7,stroke:#92400e,stroke-width:2px
    style B fill:#dbeafe,stroke:#1e40af,stroke-width:2px
    style F fill:#dcfce7,stroke:#166534,stroke-width:2px
    style G fill:#fee2e2,stroke:#991b1b,stroke-width:2px
```

---

## ⏰ Time-Based Validation

```mermaid
gantt
    title SmartCare Plan Timeline Validation
    dateFormat YYYY-MM-DD
    axisFormat %b %Y
    
    section Plan Lifecycle
    Plan Activated       :active, a1, 2026-01-01, 1d
    Plan Valid Period    :active, a2, after a1, 364d
    Plan Expires         :crit, m1, 2026-12-31, 1d
    
    section Current Time Checks
    During Valid Period  :done, t1, 2026-03-28, 1d
    After Expiration     :crit, t2, 2027-01-01, 1d
    
    section Decision Points
    t1 Check Result      :active, c1, 2026-03-28, 1d
    t2 Check Result      :crit, c2, 2027-01-01, 1d
    
    c1 : FREE ✅
    c2 : PAYMENT ❌
```

---

## 🔄 State Management Flow

```mermaid
stateDiagram-v2
    [*] --> Loading: Page Init
    Loading --> CheckingPlan: Call _checkSmartPlanStatus()
    
    state CheckingPlan {
        [*] --> QueryFirestore
        QueryFirestore --> ValidateConditions
        ValidateConditions --> HasResults{Has Active Plan?}
        
        HasResults -->|YES ✅| PlanFound
        HasResults -->|NO ❌| NoPlan
        
        PlanFound --> [*]
        NoPlan --> [*]
    end
    
    CheckingPlan --> PlanActive: Found Active Plan
    CheckingPlan --> PlanInactive: No Active Plan
    
    PlanActive --> BuildUI: Set _hasActiveSmartPlan = true
    PlanInactive --> BuildUI: Set _hasActiveSmartPlan = false
    
    BuildUI --> ShowBadge{Has Smart Plan?}
    ShowBadge -->|YES ✅| DisplayGreenBadge
    ShowBadge -->|NO ❌| NoBadge
    
    BuildUI --> ShowFeeCard{Has Smart Plan?}
    ShowFeeCard -->|YES ✅| GreenFreeCard
    ShowFeeCard -->|NO ❌| BluePaidCard
    
    BuildUI --> UserSubmits: Tap Submit Button
    
    UserSubmits --> CheckAgain{Has Smart Plan?}
    CheckAgain -->|YES ✅| SaveDirect
    CheckAgain -->|NO ❌| OpenRazorpay
    
    SaveDirect --> Success
    OpenRazorpay --> PaymentResult{Payment OK?}
    PaymentResult -->|YES ✅| SaveWithPayment
    PaymentResult -->|NO ❌| ShowError
    
    SaveWithPayment --> Success
    Success --> [*]
    
    note right of PlanActive
        Conditions Met:
        - patientId matches
        - status = 'active'
        - expiresAt > now()
    end note
    
    note right of SaveDirect
        Appointment Data:
        - isPaid: true
        - paymentMethod: SmartCare Plan
        - amountPaid: 0
    end note
    
    note right of SaveWithPayment
        Appointment Data:
        - isPaid: true
        - paymentMethod: Razorpay
        - paymentId: pay_xyz
        - amountPaid: 500
    end note
```

---

## 📱 User Journey Comparison

```mermaid
journey
    title Patient WITH SmartCare Plan
    section Booking Flow
      Search Doctor: 5: Patient
      Select Hospital: 5: Patient
      Choose Time Slot: 5: Patient
      Fill Details: 5: Patient
      Confirm Appointment: 5: Patient
    section System Processing
      Check Plan Status: 5: System
      Validate Expiration: 5: System
      Detect Active Plan: 5: System
      Waive Fee: 5: System
      Save Directly: 5: System
    section User Feedback
      See FREE Badge: 5: Patient
      Skip Payment: 5: Patient
      Get Confirmation: 5: Patient
      View Appointment: 5: Patient

    title Patient WITHOUT SmartCare Plan
    section Booking Flow
      Search Doctor: 5: Patient
      Select Hospital: 5: Patient
      Choose Time Slot: 5: Patient
      Fill Details: 5: Patient
      Confirm Appointment: 5: Patient
    section System Processing
      Check Plan Status: 5: System
      No Active Plan: 5: System
      Fetch Consultation Fee: 5: System
      Require Payment: 5: System
      Open Razorpay: 5: System
    section User Feedback
      See Fee Amount: 5: Patient
      Pay via Razorpay: 5: Patient
      Get Confirmation: 5: Patient
      View Appointment: 5: Patient
```

---

## 🎯 Decision Matrix

```mermaid
quadrantChart
    title "SmartCare Plan Decision Matrix"
    x-axis "Low Value" --> "High Value"
    y-axis "Low Priority" --> "High Priority"
    quadrant-1 "Premium Features"
    quadrant-2 "Standard Features"
    quadrant-3 "Basic Features"
    quadrant-4 "Enhanced Features"
    
    "FREE Consultations": [0.9, 0.95]
    "Skip Payment": [0.85, 0.9]
    "Priority Booking": [0.75, 0.8]
    "Plan Expiration Check": [0.95, 0.95]
    "Visual Feedback": [0.7, 0.75]
    "Auto-Detection": [0.9, 0.85]
```

---

## 🔐 Security & Validation Layers

```mermaid
flowchart TB
    subgraph "Layer 1: Client-Side"
        A1[Check _hasActiveSmartPlan]
        A2[Validate locally]
        A3[Update UI accordingly]
    end
    
    subgraph "Layer 2: Firestore Query"
        B1[Query smartcareplans]
        B2[Filter by patientId]
        B3[Filter by status]
        B4[Filter by expiresAt]
    end
    
    subgraph "Layer 3: Server-Side Recommended"
        C1[Cloud Function validation]
        C2[Double-check plan status]
        C3[Log transaction]
        C4[Prevent fraud]
    end
    
    subgraph "Layer 4: Firestore Rules"
        D1[Authentication check]
        D2[Ownership verification]
        D3[Access control]
    end
    
    A1 --> B1
    B1 --> B2
    B2 --> B3
    B3 --> B4
    B4 --> C1
    C1 --> C2
    C2 --> C3
    C3 --> C4
    C4 --> D1
    D1 --> D2
    D2 --> D3
    D3 --> Save[Save Appointment]
    
    style A1 fill:#dbeafe,stroke:#1e40af
    style B1 fill:#dbeafe,stroke:#1e40af
    style C1 fill:#fef3c7,stroke:#92400e
    style D1 fill:#dcfce7,stroke:#166534
```

---

## 📊 Analytics Tracking Points

```mermaid
flowchart LR
    A[Event: Plan Check] --> B{Result?}
    B -->|Active ✅| C[Track: ActivePlanDetected]
    B -->|Inactive ❌| D[Track: NoActivePlan]
    
    C --> E[Event: Book FREE Appointment]
    E --> F[Track: SmartPlanBooking]
    F --> G[Record: planId, doctorId, savings]
    
    D --> H[Event: Pay for Appointment]
    H --> I[Track: RegularBooking]
    I --> J[Record: amount, paymentMethod]
    
    C --> K[Daily: Check Plan Expirations]
    K --> L[Send: Expiration Warnings]
    
    style C fill:#dcfce7,stroke:#166534
    style E fill:#dcfce7,stroke:#166534
    style F fill:#dcfce7,stroke:#166534
    style D fill:#fee2e2,stroke:#991b1b
    style H fill:#fee2e2,stroke:#991b1b
```

---

## 🎨 UI State Machine

```mermaid
stateDiagram-v2
    [*] --> Initial: Page Load
    
    state "Loading States" as LS {
        Initial --> CheckingPlan: Start
        CheckingPlan --> PlanVerified: Success
        CheckingPlan --> PlanError: Failure
    }
    
    state "Display States" as DS {
        PlanVerified --> ShowFreeUI: Has Plan
        PlanVerified --> ShowPaidUI: No Plan
        
        ShowFreeUI --> GreenTheme
        ShowPaidUI --> BlueTheme
    }
    
    state "Action States" as AS {
        GreenTheme --> SubmitFree: User Taps Submit
        BlueTheme --> SubmitPaid: User Taps Submit
        
        SubmitFree --> SaveAppointment
        SubmitPaid --> OpenPayment
        
        OpenPayment --> PaymentSuccess
        OpenPayment --> PaymentFailed
        
        PaymentSuccess --> SaveAppointment
        PaymentFailed --> RetryPayment
    }
    
    SaveAppointment --> ShowSuccess
    ShowSuccess --> NavigateAway
    NavigateAway --> [*]
    
    PlanError --> ShowError
    ShowError --> RetryCheck
    RetryCheck --> CheckingPlan
```

---

**Version**: 1.0  
**Last Updated**: March 28, 2026  
**Purpose**: Visual documentation for SmartCare Plan booking flow
