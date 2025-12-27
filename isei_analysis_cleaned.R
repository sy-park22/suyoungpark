# ==============================================================================
# KELS ISEI 분석: 사교육이 기대 직업지위에 미치는 영향
# 작성일: 2025
# ==============================================================================

library(readxl)
library(haven)
library(dplyr)
library(psych)
library(stargazer)
library(ggplot2)
library(gridExtra)
library(corrplot)
library(sjPlot)

# ==============================================================================
# 0. 경로 설정 (사용자 환경에 맞게 수정하세요)
# ==============================================================================
DATA_DIR <- "/Users/suyoung/Documents/KELS data"
RESEARCH_DIR <- "/Users/suyoung/Documents/Research/CIES 2026"

# ==============================================================================
# 1. 종속변수: ISEI (기대 직업 지위)
# ==============================================================================
cat("\n", rep("=", 70), "\n")
cat("[1] 종속변수: ISEI 직업지위 (기대 직업 지위)\n")
cat(rep("=", 70), "\n")

df_isei <- read_excel(file.path(RESEARCH_DIR, "KELS_Coding_08_23_25_coded_v2.xlsx")) %>%
  select(L2SID, `L2Y6_ISEI-08`) %>%
  rename(isei_score = `L2Y6_ISEI-08`) %>%
  mutate(isei_score = as.numeric(isei_score))

cat("\n[기술통계] ISEI 요약:\n")
print(psych::describe(df_isei$isei_score) %>% select(n, mean, sd, min, max))
cat("결측치(NA):", sum(is.na(df_isei$isei_score)), "명\n")

# 특수 응답 코드(9994~9999) 확인
isei_special <- df_isei %>%
  filter(isei_score >= 9994 & isei_score <= 9999) %>%
  group_by(isei_score) %>%
  tally()

if(nrow(isei_special) > 0) {
  cat("\n특수 응답 코드 발견:\n")
  print(isei_special)
}

# ==============================================================================
# 2. 6차년도 학생 데이터: 성별, 교육포부, 진로성숙도
# ==============================================================================
cat("\n", rep("=", 70), "\n")
cat("[2] 6차 학생 데이터: 성별, 교육포부, 진로성숙도\n")
cat(rep("=", 70), "\n")

df_s_6_raw <- read_dta(file.path(DATA_DIR, "KELS2013_6차/1. L2Y6S_Student.dta")) %>%
  mutate(across(where(is.numeric), ~ifelse(. < 0, NA, .)))

# 성별 변수 찾기
gen_col <- grep("GEN", names(df_s_6_raw), value = TRUE)[1]
cat("\n성별 변수명:", gen_col, "\n")

# 진로성숙도 계산 (역코딩 포함)
maturity_items <- df_s_6_raw %>%
  mutate(
    L2Y6S4411_r = 6 - L2Y6S4411,
    L2Y6S4412_r = 6 - L2Y6S4412,
    L2Y6S4413_r = 6 - L2Y6S4413
  ) %>%
  select(L2Y6S4401:L2Y6S4410, L2Y6S4411_r, L2Y6S4412_r, L2Y6S4413_r,
         L2Y6S4414, L2Y6S4415)

# Cronbach's Alpha 확인
cat("\n[신뢰도 검증] 진로성숙도 Cronbach's Alpha:\n")
alpha_result <- psych::alpha(maturity_items, check.keys = FALSE)
cat("Alpha =", round(alpha_result$total$raw_alpha, 3), "\n")

# 최종 변수 생성
df_s_6 <- df_s_6_raw %>%
  mutate(
    gender_female = ifelse(!!sym(gen_col) == 2, 1, 0),
    s_edu_exp = ifelse(L2Y6S40 >= 6, NA, L2Y6S40),
    career_maturity = rowMeans(maturity_items, na.rm = TRUE)
  ) %>%
  select(L2SID, L2Y6_SCHID, gender_female, s_edu_exp, career_maturity)

cat("\n[기술통계] 학생 변수 요약:\n")
print(psych::describe(df_s_6 %>% select(gender_female, s_edu_exp, career_maturity)) %>%
        select(n, mean, sd, min, max))

# ==============================================================================
# 3. 6차년도 학부모 데이터: 교육기대, 소득, 사교육
# ==============================================================================
cat("\n", rep("=", 70), "\n")
cat("[3] 6차 학부모 데이터: 교육기대, 소득, 사교육\n")
cat(rep("=", 70), "\n")

df_p_6 <- read_dta(file.path(DATA_DIR, "KELS2013_6차/3. L2Y6P_학부모.dta")) %>%
  mutate(
    p_edu_exp = ifelse(L2Y6P04 <= 0 | L2Y6P04 == 6, NA, L2Y6P04),
    income_raw = ifelse(L2Y6P06 <= 0, NA, L2Y6P06),
    ln_income_w6 = log(income_raw),
    # 사교육 참여여부 (1:함, 2:안함)
    private_yn = ifelse(L2Y6P09_1 == 1, 1, 0),
    # 사교육비 (참여하지 않으면 0, 무응답은 NA)
    cost_raw = ifelse(L2Y6P09_2 < 0, NA, L2Y6P09_2),
    private_cost = ifelse(private_yn == 1, cost_raw, 0),
    ln_sedu = log(private_cost + 1)
  ) %>%
  select(L2SID, p_edu_exp, ln_income_w6, private_yn, private_cost, ln_sedu)

cat("\n[기술통계] 학부모 변수 요약:\n")
print(psych::describe(df_p_6 %>% select(p_edu_exp, ln_income_w6, private_yn, ln_sedu)) %>%
        select(n, mean, sd, min, max))

# 사교육비 분포 비교 (원본 vs 로그)
cat("\n[왜도 비교] 사교육비 변환 전후:\n")
cat("원본 왜도:", round(psych::describe(df_p_6$private_cost)$skew, 2), "\n")
cat("로그 왜도:", round(psych::describe(df_p_6$ln_sedu)$skew, 2), "\n")

# 시각화
p1 <- ggplot(df_p_6, aes(x = private_cost)) +
  geom_histogram(bins = 50, fill = "skyblue", color = "white") +
  labs(title = "원본: 사교육비 (만원)", x = "만원", y = "빈도") +
  theme_minimal()

p2 <- ggplot(df_p_6, aes(x = ln_sedu)) +
  geom_histogram(bins = 50, fill = "salmon", color = "white") +
  labs(title = "로그 변환: 사교육비", x = "ln(비용+1)", y = "빈도") +
  theme_minimal()

grid.arrange(p1, p2, ncol = 2)

# ==============================================================================
# 4. 6차년도 성적 데이터: 6월 모의고사
# ==============================================================================
cat("\n", rep("=", 70), "\n")
cat("[4] 6차 성적 데이터: 6월 모의고사\n")
cat(rep("=", 70), "\n")

df_a_6 <- read_dta(file.path(DATA_DIR, "KELS2013_6차/4. L2Y6A_학생평가.dta")) %>%
  mutate(
    valid = ifelse(L2Y6A01_1 == 1, 1, 0),
    kor = ifelse(valid == 1 & L2Y6A01_1_1 %in% 1:9, 9 - L2Y6A01_1_1, NA),
    mat = ifelse(valid == 1 & L2Y6A01_1_2 %in% 1:9, 9 - L2Y6A01_1_2, NA),
    eng = ifelse(valid == 1 & L2Y6A01_1_3 %in% 1:9, 9 - L2Y6A01_1_3, NA),
    achievement_w6 = rowMeans(cbind(kor, mat, eng), na.rm = FALSE)
  ) %>%
  select(L2SID, achievement_w6)

cat("\n[기술통계] 6월 모의고사 성적 (0-8점):\n")
print(psych::describe(df_a_6$achievement_w6) %>% select(n, mean, sd, min, max))

# ==============================================================================
# 5. 1차년도 데이터: 부모 교육수준 & 기초 학력
# ==============================================================================
cat("\n", rep("=", 70), "\n")
cat("[5] 1차 기초 데이터: 부모 교육수준, 기초 학력\n")
cat(rep("=", 70), "\n")

# 부모 교육수준
df_w1_p <- read_dta(file.path(DATA_DIR, "KELS2013_1차/KELS2013_1/2. L2Y1P.dta")) %>%
  mutate(
    max_ed = pmax(
      ifelse(L2Y1P0301 %in% 1:7, L2Y1P0301, NA),
      ifelse(L2Y1P0302 %in% 1:7, L2Y1P0302, NA),
      na.rm = TRUE
    ),
    paredu_year = case_when(
      max_ed == 1 ~ 6,   # 초졸
      max_ed == 2 ~ 9,   # 중졸
      max_ed == 3 ~ 12,  # 고졸
      max_ed == 4 ~ 14,  # 전문대졸
      max_ed == 5 ~ 16,  # 대졸
      max_ed == 6 ~ 18,  # 석사
      max_ed == 7 ~ 21,  # 박사
      TRUE ~ NA_real_
    )
  ) %>%
  select(L2SID, paredu_year)

# 기초 학력 (THETA 변수들 평균)
df_w1_s <- read_dta(file.path(DATA_DIR, "KELS2013_1차/KELS2013_1/1. L2Y1S.dta"))

theta_vars <- df_w1_s %>% select(ends_with("THETA"))
cat("\n기초학력 계산에 사용된 변수:", ncol(theta_vars), "개\n")
cat("변수명:", paste(names(theta_vars), collapse = ", "), "\n")

df_w1_s <- df_w1_s %>%
  mutate(across(ends_with("THETA"), ~ifelse(. < 0, NA, .))) %>%
  mutate(ability_w1 = rowMeans(select(., ends_with("THETA")), na.rm = TRUE)) %>%
  select(L2SID, ability_w1)

cat("\n[기술통계] 1차년도 변수 요약:\n")
print(psych::describe(df_w1_p$paredu_year) %>% select(n, mean, sd, min, max))
print(psych::describe(df_w1_s$ability_w1) %>% select(n, mean, sd, min, max))

# ==============================================================================
# 6. 데이터 병합 및 결측치 처리
# ==============================================================================
cat("\n", rep("=", 70), "\n")
cat("[6] 데이터 병합 및 결측치 처리\n")
cat(rep("=", 70), "\n")

# 전체 병합 (inner join)
full_data <- df_isei %>%
  inner_join(df_s_6, by = "L2SID") %>%
  inner_join(df_p_6, by = "L2SID") %>%
  inner_join(df_a_6, by = "L2SID") %>%
  inner_join(df_w1_p, by = "L2SID") %>%
  inner_join(df_w1_s, by = "L2SID")

cat("\n전체 병합 후 샘플 수:", nrow(full_data), "명\n")

# 결측치 확인
na_count <- colSums(is.na(full_data))
cat("\n변수별 결측치 개수:\n")
print(sort(na_count[na_count > 0], decreasing = TRUE))

# 특수 코드(9000 이상) NA 처리 및 결측치 제거
final_data <- full_data %>%
  mutate(across(everything(), ~as.numeric(as.character(.)))) %>%
  mutate(across(everything(), ~ifelse(. >= 9000, NA, .))) %>%
  na.omit()

cat("\n특수 코드 처리 및 결측 제거 후:", nrow(final_data), "명\n")
cat("제거된 샘플:", nrow(full_data) - nrow(final_data), "명\n")

# ==============================================================================
# 7. 기술통계 (Table 1)
# ==============================================================================
cat("\n", rep("=", 70), "\n")
cat("[7] Table 1: 최종 분석 샘플 기술통계 (N =", nrow(final_data), ")\n")
cat(rep("=", 70), "\n")

table1_data <- final_data %>%
  select(isei_score, gender_female, paredu_year, ln_income_w6,
         p_edu_exp, s_edu_exp, career_maturity, achievement_w6,
         ability_w1, private_yn, ln_sedu)

stargazer(as.data.frame(table1_data),
          type = "text",
          digits = 2,
          summary.stat = c("n", "mean", "sd", "min", "max"),
          title = "Descriptive Statistics of Final Sample")

# ==============================================================================
# 8. 상관관계 분석
# ==============================================================================
cat("\n", rep("=", 70), "\n")
cat("[8] 상관관계 분석\n")
cat(rep("=", 70), "\n")

cor_matrix <- cor(table1_data, use = "complete.obs")

stargazer(cor_matrix,
          type = "text",
          title = "Correlation Matrix",
          digits = 2)

# 시각화
corrplot(cor_matrix, method = "circle", type = "lower",
         tl.col = "black", tl.srt = 45, addCoef.col = "black",
         number.cex = 0.6, title = "Correlation Matrix",
         mar = c(0, 0, 1, 0))

# ==============================================================================
# 9. 위계적 회귀분석
# ==============================================================================
cat("\n", rep("=", 70), "\n")
cat("[9] 위계적 회귀분석: 사교육 참여 → 가정 배경 → 개인 특성\n")
cat(rep("=", 70), "\n")

# Model 1: 사교육 참여 + 성별 통제
m1 <- lm(isei_score ~ private_yn + gender_female,
         data = final_data)

# Model 2: + 가정 배경 (부모 교육, 가구 소득)
m2 <- lm(isei_score ~ private_yn + gender_female + paredu_year + ln_income_w6,
         data = final_data)

# Model 3: + 개인 특성 (기초학력, 진로성숙도, 교육포부, 학업성취)
m3 <- lm(isei_score ~ private_yn + gender_female + paredu_year + ln_income_w6 +
           ability_w1 + career_maturity + s_edu_exp + p_edu_exp + achievement_w6,
         data = final_data)

# 결과 출력
stargazer(m1, m2, m3,
          type = "text",
          column.labels = c("Model 1", "Model 2", "Model 3"),
          covariate.labels = c("사교육 참여", "여학생", "부모 교육년수",
                               "ln(가구소득)", "기초학력", "진로성숙도",
                               "학생 교육포부", "부모 교육기대", "학업성취도"),
          dep.var.labels = "기대 직업지위 (ISEI)",
          digits = 3,
          star.cutoffs = c(0.05, 0.01, 0.001))

# ==============================================================================
# 10. 상호작용 효과: 사교육 × 가구소득
# ==============================================================================
cat("\n", rep("=", 70), "\n")
cat("[10] 상호작용 효과: 사교육 참여 × 가구소득\n")
cat(rep("=", 70), "\n")

m4_interaction <- lm(isei_score ~ private_yn + gender_female + paredu_year +
                       ln_income_w6 + ability_w1 + career_maturity +
                       s_edu_exp + p_edu_exp + achievement_w6 +
                       private_yn:ln_income_w6,
                     data = final_data)

stargazer(m3, m4_interaction,
          type = "text",
          column.labels = c("Main Effects", "Interaction"),
          dep.var.labels = "기대 직업지위 (ISEI)",
          digits = 3,
          star.cutoffs = c(0.05, 0.01, 0.001))

# 상호작용 시각화
interaction_plot <- plot_model(m4_interaction, type = "pred",
                               terms = c("private_yn [0,1]", "ln_income_w6 [5.6, 6.15, 6.7]"),
                               title = "Interaction: Private Education × Household Income",
                               axis.title = c("Private Education", "Expected ISEI"),
                               legend.title = "Income Level") +
  scale_x_continuous(breaks = c(0, 1), labels = c("No", "Yes")) +
  theme_minimal()

print(interaction_plot)

# ==============================================================================
# 분석 완료
# ==============================================================================
cat("\n", rep("=", 70), "\n")
cat("분석 완료!\n")
cat("최종 샘플 수:", nrow(final_data), "명\n")
cat(rep("=", 70), "\n")
