#!/usr/bin/env groovy
// ============================================
// SHARED LIBRARY: notifySlack
// ============================================
// Gui thong bao deploy len Slack.
//
// Su dung:
// notifySlack(
//     status: 'SUCCESS',    // SUCCESS, FAILURE, STARTED
//     environment: 'prod',
//     version: 'abc1234',
//     channel: '#deployments'
// )

def call(Map config) {
    def color = [
        'SUCCESS': 'good',
        'FAILURE': 'danger',
        'STARTED': 'warning'
    ]

    def emoji = [
        'SUCCESS': ':white_check_mark:',
        'FAILURE': ':x:',
        'STARTED': ':rocket:'
    ]

    def status = config.status ?: 'SUCCESS'
    def channel = config.channel ?: '#deployments'
    def env_name = config.environment?.toUpperCase() ?: 'UNKNOWN'

    def message = """
${emoji[status]} *${status}* - ${env.JOB_NAME} #${env.BUILD_NUMBER}
*Environment:* ${env_name}
*Version:* ${config.version ?: 'N/A'}
*Branch:* ${env.BRANCH_NAME ?: 'N/A'}
*Commit:* ${env.GIT_SHORT_COMMIT ?: 'N/A'}
*Build URL:* ${env.BUILD_URL}
*Duration:* ${currentBuild.durationString?.replace(' and counting', '')}
    """.trim()

    try {
        slackSend(
            channel: channel,
            color: color[status],
            message: message
        )
    } catch (Exception e) {
        echo "Slack notification failed: ${e.message}"
        // Khong fail build chi vi Slack loi
    }
}
